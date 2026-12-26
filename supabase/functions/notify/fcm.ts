// FCM HTTP v1: a service-account JWT signed with WebCrypto is exchanged for
// an access token, which is kept in memory only. Nothing here logs.

export interface ServiceAccount {
  projectId: string;
  clientEmail: string;
  privateKey: string;
}

export type SendResult = "sent" | "unregistered" | "retryable" | "failed";

export interface FcmOptions {
  fetch: typeof fetch;
  now?: () => number;
  sleep?: (ms: number) => Promise<void>;
}

// Fixed here, not read from the key file: the signed assertion only ever goes
// to Google.
const TOKEN_URL = "https://oauth2.googleapis.com/token";
const SCOPE = "https://www.googleapis.com/auth/firebase.messaging";
const ATTEMPTS = 3;
const MAX_WAIT_MS = 2000;
const TIMEOUT_MS = 5000;

/** Null when the secret is missing or not a usable service-account key. */
export function parseServiceAccount(json: string | undefined): ServiceAccount | null {
  if (!json) return null;
  try {
    const key = JSON.parse(json);
    const { project_id: projectId, client_email: clientEmail, private_key: privateKey } = key;
    if (
      typeof projectId !== "string" || !/^[a-z0-9-]{4,40}$/.test(projectId) ||
      typeof clientEmail !== "string" || !clientEmail.includes("@") ||
      typeof privateKey !== "string" || !privateKey.includes("-----")
    ) return null;
    return { projectId, clientEmail, privateKey };
  } catch {
    return null;
  }
}

const base64Url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const encode = (value: unknown) => base64Url(new TextEncoder().encode(JSON.stringify(value)));

export async function signAssertion(account: ServiceAccount, nowMs: number): Promise<string> {
  const der = Uint8Array.from(
    atob(account.privateKey.replace(/-----[A-Z ]+-----/g, "").replace(/\s+/g, "")),
    (c) => c.charCodeAt(0),
  );
  const key = await crypto.subtle.importKey(
    "pkcs8",
    der,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const iat = Math.floor(nowMs / 1000);
  const unsigned = `${encode({ alg: "RS256", typ: "JWT" })}.${
    encode({ iss: account.clientEmail, scope: SCOPE, aud: TOKEN_URL, iat, exp: iat + 3600 })
  }`;
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(unsigned),
  );
  return `${unsigned}.${base64Url(new Uint8Array(signature))}`;
}

export class FcmClient {
  #token: { value: string; expires: number } | null = null;

  constructor(readonly account: ServiceAccount, private readonly options: FcmOptions) {}

  #now = () => (this.options.now ?? Date.now)();
  #sleep = (ms: number) =>
    (this.options.sleep ?? ((t: number) => new Promise<void>((done) => setTimeout(done, t))))(ms);

  #asking: Promise<string> | null = null;

  /** Throws when no access token can be had; the message never holds one. */
  accessToken(): Promise<string> {
    if (this.#token && this.#token.expires > this.#now()) {
      return Promise.resolve(this.#token.value);
    }
    // Sends running side by side share one request.
    return this.#asking ??= this.#askForToken().finally(() => this.#asking = null);
  }

  async #askForToken(): Promise<string> {
    const assertion = await signAssertion(this.account, this.#now());
    const response = await this.options.fetch(TOKEN_URL, {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({
        grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
        assertion,
      }),
      signal: AbortSignal.timeout(TIMEOUT_MS),
    });
    if (!response.ok) {
      await response.body?.cancel();
      throw new Error(`oauth ${response.status}`);
    }
    const body = await response.json();
    if (typeof body.access_token !== "string") throw new Error("oauth answer");
    const life = typeof body.expires_in === "number" ? body.expires_in : 3600;
    this.#token = { value: body.access_token, expires: this.#now() + (life - 60) * 1000 };
    return body.access_token;
  }

  /** One message; 429, 5xx and network errors are tried again, a few times. */
  async send(message: Record<string, unknown>): Promise<SendResult> {
    let renewed = false;
    for (let attempt = 1; attempt <= ATTEMPTS; attempt++) {
      let wait = 250 * 2 ** (attempt - 1);
      try {
        const response = await this.options.fetch(
          `https://fcm.googleapis.com/v1/projects/${this.account.projectId}/messages:send`,
          {
            method: "POST",
            headers: {
              Authorization: `Bearer ${await this.accessToken()}`,
              "Content-Type": "application/json",
            },
            body: JSON.stringify({ message }),
            signal: AbortSignal.timeout(TIMEOUT_MS),
          },
        );
        if (response.ok) {
          await response.body?.cancel();
          return "sent";
        }
        const text = await response.text();
        // Only this answer says the token is gone. A 400 can also mean our
        // message was wrong, which must not delete anyone's token.
        if (isUnregistered(text)) return "unregistered";
        if (response.status === 401 && !renewed) {
          renewed = true;
          this.#token = null;
          continue;
        }
        if (response.status !== 429 && response.status < 500) return "failed";
        const after = Number(response.headers.get("Retry-After"));
        if (after > 0) wait = after * 1000;
      } catch {
        // Network, timeout or no access token: worth another try.
      }
      if (attempt < ATTEMPTS) await this.#sleep(Math.min(wait, MAX_WAIT_MS));
    }
    return "retryable";
  }
}

function isUnregistered(body: string): boolean {
  try {
    const details = JSON.parse(body)?.error?.details;
    return Array.isArray(details) && details.some((d) => d?.errorCode === "UNREGISTERED");
  } catch {
    return false;
  }
}
