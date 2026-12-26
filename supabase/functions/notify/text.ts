// The words of a push (spec 17). Never a story title; a name only when the
// phone turned names on (spec 15 D1).

export type Locale = "ar" | "en";
export type Kind = "new_story" | "member_joined";
export interface Sender {
  name: string | null;
  gender: string | null;
}

/** A name fit for a lock screen: one line, no direction overrides, short. */
export function cleanName(name: string | null | undefined): string | null {
  if (!name) return null;
  const clean = name
    .replace(/[\p{Cc}\u200e\u200f\u061c\u202a-\u202e\u2066-\u2069]/gu, " ")
    .replace(/\s+/g, " ")
    .trim();
  return clean ? Array.from(clean).slice(0, 60).join("") : null;
}

export function messageText(kind: Kind, locale: Locale, sender: Sender | null): string {
  const name = cleanName(sender?.name);
  const gender = sender?.gender;
  if (kind === "new_story") {
    if (locale === "en") {
      return name ? `${name} shared a story with you` : "A new family story was shared with you";
    }
    if (!name) return "حكاية عيلة جديدة اتشاركت معاك";
    if (gender === "female") return `${name} شاركتك حكاية`;
    if (gender === "male") return `${name} شاركك حكاية`;
    return `حكاية جديدة من ${name}`;
  }
  if (locale === "en") {
    return name ? `${name} joined the family` : "Someone new joined your family";
  }
  if (!name) return "حد جديد انضم لعيلتك";
  if (gender === "female") return `${name} انضمت للعيلة`;
  if (gender === "male") return `${name} انضم للعيلة`;
  return `عضو جديد في العيلة: ${name}`;
}
