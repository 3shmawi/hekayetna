# Spec 16 · Join in one tap, share with care, find anything fast

Status: sections 3 and 4 built (flag `share_and_search`). Of 1 and 2, what needs no domain or provider account is built: email code (flag `email_code`), `/j/<code>`, the invite sheet, paste your invite (flag `join_links`), `website/j.html`. Not built: app links, install referrer, Apple and Google, website deploy (D1, D2). Nothing checked on a device.
PR title: `feat: one-tap invite links, easier sign-in and faster search`
Branch: `feat/16-join-and-share` · Depends on: 06 (merged), 12 · Flag: `join_links`

## Why

Today joining means: get a WhatsApp message, install the app, create an
account with an email and a password, then find the code again and type
it. Every step loses people, older relatives most. Sharing must stay
private by default but be obvious, and finding "the story about the
railway" must take seconds.

## Design references (`#artboard-R7Join`, canvas in spec 11)

- Invite sheet: the link card ("hekayetna.app/j/7K4QM9"), **Send on
  WhatsApp**, **Copy link**, **Show QR**, and the code in small type.
- Web landing (`website/j.html`): "You're invited to a family on
  Hekayetna", the two store buttons, the code with Copy, a privacy line.
- First launch with an invite: "Joining a family? Paste your invite"
  (paste button) / type the code.
- Join confirmation (existing `/join/<code>` screen, restyled).
- Story preview menu (spec 11) for the creator: **Invite someone to hear
  this** (sends the family invite and remembers the story).
- Card subtitle: a small audience icon after the time for the creator's own
  stories: lock (only you), two people (chosen people), house (family).
- Search: one field over people, stories and topics; results grouped
  ("People", "Stories"); recent searches.

## Code to read first

`lib/features/family/**` (invite page, join screen, `invite_code.dart`,
`invite_actions.dart`), `lib/core/router/**`, `docs/deep_links.md`,
`website/`, `lib/features/auth/**`, `lib/features/stories/data/story_search.dart`.

## Scope

### 1. Invite links that open the app (needs D1)

- Link: `https://<domain>/j/<CODE>` (short path for WhatsApp previews).
  The router maps `/j/:code` to the existing join flow.
- `app_links` (pin + date) for Android App Links and iOS Universal Links;
  `website/.well-known/assetlinks.json` and `apple-app-site-association`
  (paths `/j/*` only), Associated Domains entitlement, intent filter with
  `autoVerify` (docs/deep_links.md has the steps).
- Not installed: the web page above. **Android**: the Play link carries the
  code as an install referrer (`referrer=code%3D7K4QM9`), read once at first
  launch (`play_install_referrer`, pin it) → join screen directly.
  **iOS**: no referrer exists; first launch shows "Paste your invite"
  (system paste button, no silent clipboard read) and the code field.
- WhatsApp message (both languages): "Join our family on Hekayetna to hear
  our stories: https://<domain>/j/7K4QM9".
- The website gets a deploy (GitHub Pages or the chosen host) in this PR's
  docs, with the owner steps in `docs/release.md`.

### 2. Easier sign-in (needs D2)

Default proposal: **Sign in with Apple** (iOS, required by App Store rule
4.8 once any third-party sign-in is offered), **Sign in with Google**, and
**email code** (a 6-digit code by email, no password to remember). The
current email + password stays for existing accounts. Apple and Google come
from the kit: `scripts/add_module.sh auth=social` (run it first and build on
what it adds); the email code is Supabase `signInWithOtp` + `verifyOTP`.
Owner setup (Apple Services ID and key, Google OAuth clients, Supabase
providers) is listed in `docs/release.md`; no secrets in the app.

### 3. Share with care

- Audience icon on the creator's cards (artboard), with an accessibility
  label ("Only you can hear this").
- **Invite someone to hear this**: sends the normal family invite; the app
  remembers (locally) the story and the time. When a new member appears in
  the next syncs, the creator gets a quiet card on Home: "Nour joined. Let
  her hear 'The first Om Ali'?" → **Share** (adds her as a recipient) or
  **Not now**. Nothing is shared automatically.
- The join screen tells the new member what they'll see: "You'll hear the
  stories people choose to share with you. Nothing you record is shared
  until you choose."

### 4. Find anything fast

- Search runs on the local database (spec 12): instant, offline.
- One field; results grouped **People** (tap = their page) and
  **Stories**; topics and decades as chips under the field (moved from the
  old feed filter row in spec 11).
- Recent searches (local, last 8, clearable).
- Arabic normalisation rules stay (`normalizeForSearch`). Transcripts
  (spec 10) join the index when they exist.

## Acceptance criteria

- **AC-1** `/j/<code>` opens the join flow from a cold start and a warm
  start; hostile codes never crash or redirect (security tests).
- **AC-2** `assetlinks.json` and AASA validate (Flutter DevTools deep link
  validator, Apple's AASA check), steps in the PR.
- **AC-3** Android install referrer joins after install (manual, in the PR).
- **AC-4** Paste invite on iOS uses the system paste control; no silent
  clipboard read (code review + widget test).
- **AC-5** Apple, Google and email-code sign-in (D2) with tests on the auth
  service fakes; account deletion still deletes everything.
- **AC-6** Audience icon and the "joined, share?" card (goldens, unit test
  for the pending-invite rule).
- **AC-7** Search over people and stories offline (unit + widget tests,
  hostile input).
- **AC-8** Docs: deep_links.md, auth.md, invite.md, search.md, release.md
  (domain, store and console steps), privacy policy (sign-in providers).

## Analytics

`invite_link_shared` {via: whatsapp|copy|qr}, `join_opened` {via:
link|referrer|paste|code}, `join_completed`, `story_share_suggested`,
`story_share_suggestion_accepted`, `sign_in` {method}. No codes or names.

## Owner decisions

- **D1 Domain** for links and the website (for example `hekayetna.app`):
  buy it, point it at the website host. Until then links use
  `familystories://join/<code>` (works only when the app is installed).
- **D2 Sign-in methods**: Apple + Google + email code (default proposal) ·
  keep email + password only.

## Deviations (sections 3 and 4)

- Flag `share_and_search`, not `join_links` (kept for section 1).
- **Family-shared stories and new members.** A family share is a snapshot
  (migration 0003): people who join later do not get it. The app's update
  cannot add one person to a family story without changing who else hears it,
  so such a story shows no card and has no **Invite someone to hear this**.
  The house icon and "The whole family can hear this" mean the family at the
  time of sharing. Owner decision: whether people who join later should be
  offered older family stories.
- "Join dates" come from `family_memberships.joined_at`, now read by the
  member list (no migration).
- Only an anniversary card outranks the "joined, share?" card; the memories
  row stays under the people rail.
- A person in search opens with `go`, so Back returns to the Family tab.
- Chips and offline search already existed; search was not moved.
- Share needs the server: it is not queued offline.

## Copy for owner review

| English | Arabic |
|---|---|
| Only you can hear this | إنت بس اللي تقدر تسمعها |
| Chosen people can hear this | اللي إنت مختارهم بس يقدروا يسمعوها |
| The whole family can hear this | العيلة كلها تقدر تسمعها |
| Invite someone to hear this | اعزم حد يسمعها |
| {gender, select, female{{name} joined. Let her hear “{title}”?} male{{name} joined. Let him hear “{title}”?} other{{name} joined. Let them hear “{title}”?}} | {gender, select, female{{name} انضمت للعيلة. تسمّعها «{title}»؟} male{{name} انضم للعيلة. تسمّعه «{title}»؟} other{{name} معانا دلوقتي. تشارك «{title}» مع {name}؟}} |
| Share | شارك |
| Not now | مش دلوقتي |
| Shared with {name} | اتشاركت مع {name} |
| Couldn't share it. Check your connection and try again. | ماعرفناش نشاركها. اتأكد من الإنترنت وجرّب تاني. |
| You'll hear the stories people choose to share with you. Nothing you record is shared until you choose. | هتسمع الحكايات اللي العيلة تختار تشاركها معاك. وأي حاجة تسجّلها مش هتتشارك غير لما إنت تختار. |
| People | الناس |
| Stories | الحكايات |
| Recent searches | دوّرت قبل كده على |
| Clear | امسح |
| Remove “{query}” | شيل «{query}» |

## Deviations (sections 1 and 2)

- No domain: no `app_links` package, `.well-known` files, `autoVerify`,
  associated domains or Android install referrer. Owner steps are in
  deep_links.md and release.md.
- Apple and Google sign-in not built.
- iOS paste: a true `UIPasteControl` needs a native plugin. The field's system
  Paste menu does it (no permission prompt, no silent read); Android has a
  button that reads the clipboard on tap.
- Without a website the message has the code and instructions but no link (a
  `familystories:` link can't be tapped in a chat), and "Copy link" is "Copy
  invitation". The QR code still holds the app link.
- "Share another way" (system share sheet) stays under the spec's actions.
- The first-run family screen joins directly, as before (no confirm screen).
- The website deploy is gated by the `WEBSITE_DEPLOY` repository variable.
- Fixed on the way: `familystories://…` links showed "page not found"; `/join`
  (the welcome screen's invite button) had no screen; with no connection the
  sign-in screen said "not allowed" instead of "offline".

## Copy for owner review (sections 1 and 2)

| English | Arabic |
|---|---|
| That code isn't right or has expired. Check it, or send a new one. | الكود غلط أو وقته خلص. راجعه أو ابعت كود جديد. |
| Too many tries. Wait a few minutes, then try again. | محاولات كتير. استنى كام دقيقة وجرّب تاني. |
| Sign in with a code | ادخل بكود |
| We'll email you a code. No password to remember. New here? This creates your account. | هنبعتلك كود على إيميلك، من غير باسورد تفتكره. أول مرة؟ كده هيتعملك حساب. |
| Send me a code | ابعتلي كود |
| Enter the code | اكتب الكود |
| We sent a {count}-digit code to {email}. It can take a minute. | بعتنا كود من {count} أرقام على {email}. ممكن ياخد دقيقة. |
| Code from the email | الكود اللي في الإيميل |
| Send a new code | ابعت كود جديد |
| Send a new code in {seconds} s | ابعت كود جديد بعد {seconds} ثانية |
| Change email | غيّر الإيميل |
| Use a password | ادخل بالباسورد |
| Use a code instead | ادخل بكود بدل الباسورد |
| Joining a family? Paste your invite | داخل على عيلتك؟ الزق الدعوة |
| Invite message, link or code | رسالة الدعوة أو اللينك أو الكود |
| Touch and hold the box, then choose Paste. Or type the code. | دوس مطوّل على الخانة واختار «لصق». أو اكتب الكود. |
| Paste | الزق |
| We couldn't find one invite code in that. Check it and try again. | مالقيناش كود دعوة واحد في الكلام ده. راجعه وجرّب تاني. |
| Invite saved. Sign in or create your account and you'll join your family next. | حفظنا الدعوة. ادخل أو اعمل حسابك وبعدها هتنضم لعيلتك. |
| Save invite | احفظ الدعوة |
| Continue | كمّل |
| Send this to your family. They'll join {family} after signing in. | ابعت دي لأهلك. هيدخلوا {family} بعد ما يسجّلوا دخولهم. |
| Invite link | لينك الدعوة |
| Copy link | انسخ اللينك |
| Copy invitation | انسخ الدعوة |
| Link copied | اللينك اتنسخ |
| Invitation copied | الدعوة اتنسخت |
| Show QR | اعرض كود QR |
| Hide QR | اخفي كود QR |
| Join our family on Hekayetna to hear our stories: {link} | انضم لعيلتنا على حكايتنا عشان تسمع حكاياتنا: {link} |
| Join our family on Hekayetna to hear our stories. Install Hekayetna, tap “Joining a family? Paste your invite” and paste this message. Invite code: {code} | انضم لعيلتنا على حكايتنا عشان تسمع حكاياتنا. نزّل حكايتنا ودوس «داخل على عيلتك؟ الزق الدعوة» والزق الرسالة دي. كود الدعوة: {code} |
