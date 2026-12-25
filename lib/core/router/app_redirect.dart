import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/core/auth/auth_redirect.dart';
import 'package:family_stories/core/backend/backend.dart';
import 'package:family_stories/core/router/elder_redirect.dart';
import 'package:family_stories/features/elder/data/elder_mode.dart';
import 'package:family_stories/features/onboarding/data/onboarding.dart';
import 'package:flutter/foundation.dart';

/// Every app-wide redirect, in order (first match wins). The router calls
/// this on each navigation and again when [redirectChanges] fires.
String? appRedirect(Uri uri) {
  final onboarding = onboardingRedirect(uri, seen: Onboarding.seen.value);
  if (onboarding != null) return onboarding;
  final auth = authRedirect(
    uri,
    signedIn: Auth.isSignedIn,
    // Demo mode (no backend configured) keeps every path reachable so the
    // app stays explorable on its in-memory repositories. It does not count
    // as signed in: /sign-in must still open (it used to bounce to home and
    // left a duplicate page key in the navigator).
    demoBypass: demoModeSignedInOverride ?? !Backend.isConfigured,
    passwordRecovery: Auth.passwordRecovery.value,
  );
  if (auth != null) return auth;
  return elderRedirect(uri, active: ElderMode.active.value);
}

/// Test hook: forces the demo-mode bypass on/off. Null (the default)
/// derives it from [Backend.isConfigured].
bool? demoModeSignedInOverride;

/// What [appRedirect] depends on.
Listenable get redirectChanges =>
    Listenable.merge([Auth.changes, Onboarding.seen, ElderMode.active]);
