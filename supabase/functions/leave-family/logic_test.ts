import { type Deps, handle } from "./logic.ts";
import { cleanDeletedFamily, type FileRow } from "../_shared/files.ts";

const SPACE = "11111111-1111-4111-8111-111111111111";

function equal(actual: unknown, expected: unknown) {
  const [a, b] = [JSON.stringify(actual), JSON.stringify(expected)];
  if (a !== b) throw new Error(`expected ${b}, got ${a}`);
}

function setup(over: Partial<Deps> = {}, files: FileRow[] = []) {
  const calls: unknown[][] = [];
  let left = [...files];
  const deps: Deps = {
    userOf: (t) => Promise.resolve(t === "good" ? "user-1" : null),
    leave: (u, s) => {
      calls.push(["leave", u, s]);
      return Promise.resolve({ familyDeleted: true });
    },
    filesOfDeletedFamily: () => Promise.resolve(left.slice(0, 1000)),
    remove: (bucket, names) => {
      calls.push(["remove", bucket, names.length]);
      left = left.filter((f) => f.bucket_id !== bucket || !names.includes(f.name));
      return Promise.resolve();
    },
    ...over,
  };
  return { deps, calls };
}

const post = (body: unknown, token = "good") =>
  new Request("https://x.test", {
    method: "POST",
    headers: token ? { Authorization: `Bearer ${token}` } : {},
    body: typeof body === "string" ? body : JSON.stringify(body),
  });

Deno.test("the last member: the family's files are removed", async () => {
  const { deps, calls } = setup({}, [
    { bucket_id: "story-audio", name: "a" },
    { bucket_id: "family-photos", name: "b" },
  ]);
  const res = await handle(post({ space_id: SPACE }), deps);
  equal([res.status, await res.json()], [200, { left: true, family_deleted: true }]);
  equal(calls, [["leave", "user-1", SPACE], ["remove", "story-audio", 1], ["remove", "family-photos", 1]]);
});

Deno.test("others stay: no file is touched", async () => {
  const { deps, calls } = setup(
    { leave: () => Promise.resolve({ familyDeleted: false }) },
    [{ bucket_id: "story-audio", name: "a" }],
  );
  equal(await (await handle(post({ space_id: SPACE }), deps)).json(), { left: true, family_deleted: false });
  equal(calls, []);
});

Deno.test("already out answers the same and touches nothing", async () => {
  const { deps, calls } = setup({ leave: () => Promise.resolve(null) });
  equal((await handle(post({ space_id: SPACE }), deps)).status, 200);
  equal(calls, []);
});

Deno.test("a user id in the body is ignored", async () => {
  const { deps, calls } = setup();
  await handle(post({ space_id: SPACE, user_id: "someone-else" }), deps);
  equal(calls[0], ["leave", "user-1", SPACE]);
});

Deno.test("no session, a bad session and hostile bodies are refused", async () => {
  const { deps, calls } = setup();
  equal((await handle(post({ space_id: SPACE }, ""), deps)).status, 401);
  equal((await handle(post({ space_id: SPACE }, "bad"), deps)).status, 401);
  for (const body of ["", "nope", "null", "[]", { space_id: 7 }, { space_id: "' or 1=1 --" }]) {
    equal((await handle(post(body), deps)).status, 400);
  }
  equal((await handle(new Request("https://x.test"), deps)).status, 405);
  equal(calls, []);
});

Deno.test("a file error doesn't undo leaving", async () => {
  const { deps } = setup({ remove: () => Promise.reject(new Error("x")) }, [
    { bucket_id: "story-audio", name: "a" },
  ]);
  equal((await handle(post({ space_id: SPACE }), deps)).status, 200);
});

Deno.test("a database error is a failure", async () => {
  const { deps } = setup({ leave: () => Promise.reject(new Error("x")) });
  equal((await handle(post({ space_id: SPACE }), deps)).status, 500);
});

Deno.test("more files than one answer holds are all removed", async () => {
  const files = Array.from({ length: 2300 }, (_, i) => ({ bucket_id: "story-audio", name: `${i}` }));
  const { deps, calls } = setup({}, files);
  equal(await cleanDeletedFamily(deps, SPACE), true);
  equal(calls.map((c) => c[2]), [1000, 1000, 300]);
});
