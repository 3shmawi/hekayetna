import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/core/auth/auth_redirect.dart';
import 'package:family_stories/core/backend/backend.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/router/elder_redirect.dart';
import 'package:family_stories/features/elder/data/elder_mode.dart';
import 'package:family_stories/features/family/data/pending_join.dart';
import 'package:family_stories/features/family/domain/invite_code.dart';
import 'package:family_stories/features/onboarding/data/onboarding.dart';
import 'package:flutter/foundation.dart';

/// Every app-wide redirect, in order (first match wins). The router calls
/// this on each navigation and again when [redirectChanges] fires.
String? appRedirect(Uri uri) {
  // `familystories://join/<code>` reaches the router as it was opened; its
  // first piece is the host, not part of the path.
  final internal = schemeLocation(uri);
  if (internal != null) return internal;
  _rememberInvite(uri);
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
  final elder = elderRedirect(uri, active: ElderMode.active.value);
  if (elder != null) return elder;
  // An invite entered while signed out, after signing in.
  if (uri.path == AppRoutes.home && Auth.isSignedIn) {
    final code = PendingJoin.takeForRedirect();
    if (code != null) return AppRoutes.joinWith(code);
  }
  return null;
}

/// The path inside the app for a link with the app's own scheme; null for
/// anything else. The sign-in callback goes home (the auth client reads it by
/// itself).
String? schemeLocation(Uri uri) {
  if (uri.scheme != InviteLinks.scheme) return null;
  if (uri.host == 'auth-callback') return AppRoutes.home;
  final path = uri.host.isEmpty ? uri.path : '/${uri.host}${uri.path}';
  if (!path.startsWith('/') || path.startsWith('//')) return AppRoutes.home;
  return Uri(path: path, query: uri.hasQuery ? uri.query : null).toString();
}

/// Keeps the code of an invite link opened while signed out.
void _rememberInvite(Uri uri) {
  if (!PendingJoin.enabled || Auth.isSignedIn) return;
  final segments = uri.pathSegments;
  if (segments.length != 2) return;
  if ('/${segments.first}' != AppRoutes.join &&
      '/${segments.first}' != AppRoutes.joinShort) {
    return;
  }
  final code = InviteCode.parse(segments.last);
  // Keep the first time: opening the same link again doesn't extend it.
  if (code != null && code.value != PendingJoin.code) PendingJoin.save(code);
}

/// Test hook: forces the demo-mode bypass on/off. Null (the default)
/// derives it from [Backend.isConfigured].
bool? demoModeSignedInOverride;

/// What [appRedirect] depends on.
Listenable get redirectChanges =>
    Listenable.merge([Auth.changes, Onboarding.seen, ElderMode.active]);
