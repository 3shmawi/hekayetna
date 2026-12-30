# Deep links

Routing uses go_router; every route in `lib/core/router/app_routes.dart` is
also a deep link.

| Path | Screen |
|---|---|
| `/` | Home |
| `/settings` | Settings (a tab; its sub-pages below open inside it, under the tab bar) |
| `/settings/storage` | Storage: space used, limit, automatic downloads. Takes no parameters; opens Settings while the `audio_cache` flag is off or nobody is signed in |
| `/settings/export` | Download our stories (spec 18; signed-in only). Takes no parameters and starts nothing by itself; opens Settings while the `export_archive` flag is off |
| `/settings/reminders` | Reminders (spec 15). Takes no parameters; opens Settings while the `memories` flag is off |
| `/memories/<kind>/<id>` | Opened by a reminder (spec 15; signed-in only). `kind` is `anniversary`, `birthday`, `on_this_day`, `told_about_this_time`, `not_heard` or `question`; `id` is up to 64 of `A-Z a-z 0-9 _ -`. Opens the story, person or Record; anything unknown or not available, or the flag off, opens Home. Query text is ignored |
| `/easy`, `/easy/listen`, `/easy/record` | Elder mode home, listen and record (spec 08; signed-in only). Take no parameters. While elder mode is on, every other link except sign-in, `/new-password` and `/welcome` lands on `/easy`; while it is off (or the `elder_mode` flag is), these open Home |
| `/sign-in` | Sign in / create account (`?from=<path inside the app>`) |
| `/account` | Account — signed-in only |
| `/new-password` | Set a new password after a reset link — signed-in only |
| `/welcome` | First-launch welcome (shown once instead of `/`) |
| `/join/<code>` | Confirm joining a family (7-character short code or old UUID code); signed-in only |
| `/family/invite` | Invite page: code, QR, share (signed-in only) |
| `/j/<code>` | The short form of `/join/<code>` in invite links (spec 16); same parsing and sign-in rules, works with the `join_links` flag off too |
| `/join` | Paste or type an invite (flag `join_links`, on unless turned off; signed-in only, opens Home while off). With a stored invite it opens that invite's confirm screen |
| `/record` | Record. `?about=<person id>` starts "a memory of" them (spec 09): used only while the `remembrance` flag is on and the id is a person of this family who has passed; anything else is ignored |
| `/family/people/<id>` | A person (signed-in only). Someone who has passed gets the remembrance page while `remembrance` is on; `?view=details` (only that exact value) opens the plain page with photos and relationships |
| `/stories/search` | Search stories (signed-in only). Opens over the tab bar; takes no parameters, any `?query` is ignored. Registered before `/stories/<id>` |
| `/stories/<id>/words` | The words of a story (spec 10; signed-in only). Takes no parameters; with the `transcripts` flag off it opens the story |
| `/family/manage` | People & members: the directory list, add a person, remove members (signed-in only) |

## Custom scheme
`familystories://<path>`, for example `familystories://settings` — test with:
```bash
adb shell am start -a android.intent.action.VIEW -d "familystories://settings"
xcrun simctl openurl booted "familystories://join/7K4QM9X"
```
The first piece of the address is a URL "host" (`settings`, `join`), so the
router's redirect rewrites it into the path (`schemeLocation` in
`core/router/app_redirect.dart`). Before spec 16 it did not, and
`familystories://join/<code>` showed "page not found".
`familystories://auth-callback` (mail links) goes to Home.

## https links (App Links / Universal Links) — owner steps, not done
No domain yet, so there is no `.well-known` file, no `autoVerify` and no
associated-domains entitlement in the repository. Once the domain exists
(release.md → "Invite links and the website"):
1. `website/.well-known/assetlinks.json`, from Google's "Verify Android App
   Links" docs: relation `delegate_permission/common.handle_all_urls`, package
   `com.mohager.hekayetna`, SHA-256 from Play Console → Setup → App signing →
   "App signing key certificate".
2. `website/.well-known/apple-app-site-association` (no extension, served as
   `application/json`, no redirect), from Apple's "Supporting associated
   domains" docs: app ID `<TEAM_ID>.com.mohager.hekayetna`, paths `/j/*` only.
3. `AndroidManifest.xml`: an intent filter with `android:autoVerify="true"`,
   `VIEW`, `DEFAULT`, `BROWSABLE`, scheme `https`, host `<domain>`, path
   prefix `/j/`.
4. `ios/Runner/Runner.entitlements` with `applinks:<domain>` (set it in the
   Xcode project), and Apple Developer → Identifiers →
   `com.mohager.hekayetna` → **Associated Domains**.
5. Check with Flutter DevTools' deep link validator and on a device. Read the
   current Apple and Google docs first.

Android's install referrer (opening the join screen after installing from the
link) is not built: it needs the live page, a Play listing and a native
plugin.

## Invite links (specs 06 and 16)
`familystories://join/<CODE>` and `https://<host>/j/<CODE>` open the join
confirm screen. The code is parsed by `InviteCode.parse` before any network
call: 7 characters from the safe alphabet (no 0, O, 1, I, L), or an old UUID.
Anything else shows "invalid link" and nothing is sent to the backend.
Signed-out users are sent to sign-in first and come back (the return path is
checked to stay inside the app); with `join_links` on the code is also kept for
24 hours, so it survives creating an account. Joining only happens after the
person taps the confirm button, never from just opening the link. Links are
built in one place (`InviteLinks`): https only when `LINK_HOST` is a real
domain, the custom scheme otherwise.

Config read, not device-tested: the Android manifest has a VIEW intent filter
for scheme `familystories` (any host and path) and `Info.plist` has the
`familystories` URL type. Opening a link from the OS on a device or simulator
has not been run yet.

`/stories/<id>` (story page) opens on the root navigator, full screen without the tab bar. Back returns to the feed; the deep link works the same.
