# Feature: sign-in and account (Email + password)

## What it does
- **Sign in / create account** with email + password (`/sign-in`), with
  "Forgot password?" (reset email) and, for a new account, a confirmation
  email when the backend asks for one.
- **Account** (`/account`, Settings → Account): who is signed in, **Sign
  out**, **Delete account** (asks first). Apple and Google require in-app
  account deletion for any app with accounts; `website/privacy.html#delete`
  is the web route for the same.
- Signed-out users who open a signed-in-only path (`AppRoutes.signedInOnly`)
  land on sign-in and return to that path afterwards. `?from=` only ever
  returns to a path inside the app.

## Sign in with an emailed code (spec 16, flag `email_code`)
Dev and staging builds; production asks the PostHog flag. Off, the screen is
as above.
- Email, then **Send me a code**, then a 6-digit field
  (`AuthInput.emailCodeLength`). Arabic and Persian digits and pasted text
  around the code are accepted; the sixth digit signs in. A new code can be
  asked for after 60 seconds; **Change email** goes back.
- A new address creates the account (`signInWithOtp`, then
  `verifyOTP(type: email)`); the screen says the same for every address.
- **Use a password** opens the old form (existing accounts, reset, sign-in
  link) and **Use a code instead** comes back. `?from=` works as before.
- Wrong or expired code, too many tries and no connection each have their own
  message. The code and address are never logged.
- The hosted project must be set up first: release.md → "Email sign-in codes".
- Sign in with Apple and Google are not built (owner accounts needed).
- Tests: `test/features/auth/email_code_test.dart`,
  `test/golden/join_share_golden_test.dart`,
  `integration_test/join_share_test.dart`.

## Architecture
- `lib/core/auth/auth.dart` — `AuthService` (backend-neutral), `Auth`
  (current user + the service), `AppUser`, `UnconfiguredAuthService`
  (used while the env file is empty: everyone is signed out).
- `lib/core/auth/backend_auth.dart` — `BackendAuthService` on
  Supabase. Wired in `core/di/dependencies.dart`.
- `lib/core/auth/auth_redirect.dart` — the router's redirect and input
  checks (pure functions, unit-tested).
- `lib/features/auth/presentation/` — `SignInPage`/`SignInView`,
  `AccountPage`/`AccountView`, `NewPasswordPage`. The pages hold the
  screen's own state (busy, error) and call `Auth.service`; views are pure.
- Errors: `AuthFailure(AuthFailureReason.x)` in `core/network/app_failure.dart`,
  mapped from backend codes in `core/backend/backend_errors.dart`, with a
  message in both ARB files. A closed Apple/Google sheet
  (`cancelled`) shows nothing.
- Analytics: the user id (never the email) is sent to PostHog with
  `identify` on sign-in and `reset` on sign-out.

## Backend (Supabase)
- `supabase/migrations/0002_profiles.sql` — `profiles` (one row per user,
  made by a trigger on sign-up, RLS: own row only, `on delete cascade`).
  Template for every user-owned table.
- `supabase/tests/profiles_rls.test.sql` — a user can't read or change
  another user's row; anon sees nothing; deleting the account deletes the
  profile.
- `supabase/functions/delete-account/` — deletes the calling user (only the
  server may). Deployed on merge with the other Edge Functions. It removes
  the user's own Storage files (story audio, photos) first, then the user;
  their stories, photos and grants go by cascade (migration 0007). A family
  where they were the last member is deleted too, files included (0017).

**Set up (once, Supabase dashboard → Authentication):**
1. *Sign In / Providers → Email*: on. Keep **Confirm email** on for
   production (the app shows "check your email").
2. *URL Configuration → Redirect URLs*: add `familystories://auth-callback`
   (reset and confirmation links open the app with it).
3. *Emails*: set the templates and, before launch, your own SMTP server
   (the built-in one is rate-limited).

## Tests
- `test/core/auth/auth_redirect_test.dart` — redirects, hostile `?from=`
  values, input checks (empty, malformed, injection-like, oversized).
- `test/features/auth/presentation/` — sign-in (errors, validation, sign-up,
  reset, cancelled social sheet, RTL, accessibility) and account (sign out,
  delete with confirm, "sign in again" case) against `FakeAuthService`
  (`test/helpers/fake_auth_service.dart`).
- `test/security/deep_link_test.dart` — signed-out users can't open
  signed-in-only screens; `?from=` can't leave the app.
- Backend rules: see the backend section above.
- Integration: `integration_test/auth_test.dart` (settings → sign-in → form
  check; signing in for real needs the backend in the env file).

## Analytics events
| Event | Properties |
|---|---|
| `auth_succeeded` | `method`: `email`, `email_sign_up`, `password_reset`, `apple`, `google` |
| `auth_failed` | `method` |
| `sign_in` | `method`: `email_code`, `password` (flag `email_code`) |
| `signed_out` | — |
| `account_deleted` | — |

## Decisions & edge cases
- Auth state is app-wide and outside the state-management library
  (`Auth.user` is a `ValueNotifier`) so the router can listen to it and the
  module works the same with bloc, Riverpod or none.
- Password reset never says whether an email has an account.
- Store review: Play's *App access* and Apple's review notes need a demo
  account (`store/play_app_content.json`, `store/ios/review_information/`).

## Demo & post
- Hook: "Sign up, sign out, delete your account — all in the app."
- Scenario: `integration_test/auth_test.dart`.
