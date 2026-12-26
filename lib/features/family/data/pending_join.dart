import 'dart:async';

import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/features/family/domain/invite_code.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// An invite entered before signing in, kept on the phone so it survives
/// creating an account (the confirmation mail leaves the app). Kept for
/// [lifetime] at most, and dropped once used or at sign-out. Only the code is
/// stored; it is never logged or sent anywhere but to join.
abstract final class PendingJoin {
  static const codeKey = 'join.pending_code';
  static const timeKey = 'join.pending_code_at';
  static const lifetime = Duration(hours: 24);

  /// Whether invite links are on (flag `join_links`), read by the router.
  static bool enabled = false;

  /// Test hook.
  static DateTime Function() now = DateTime.now;

  static SharedPreferences? _prefs;
  static bool _offered = false;
  static bool _signedIn = false;

  /// Core/di/dependencies.dart, before the first frame.
  static void load(SharedPreferences prefs, {required bool enabled}) {
    _prefs = prefs;
    PendingJoin.enabled = enabled;
    _offered = false;
    _signedIn = Auth.isSignedIn;
    Auth.user.removeListener(_onUser);
    Auth.user.addListener(_onUser);
  }

  /// Signing out (or deleting the account) forgets the invite.
  static void _onUser() {
    final signedIn = Auth.isSignedIn;
    if (_signedIn && !signedIn) clear();
    _signedIn = signedIn;
  }

  static void save(InviteCode code) {
    _offered = false;
    if (_prefs case final prefs?) {
      unawaited(prefs.setString(codeKey, code.value));
      unawaited(prefs.setInt(timeKey, now().millisecondsSinceEpoch));
    }
  }

  /// The stored code while it is younger than [lifetime].
  static String? get code {
    final code = InviteCode.parse(_prefs?.getString(codeKey));
    final at = _prefs?.getInt(timeKey);
    if (code == null || at == null) return null;
    final age = now().difference(DateTime.fromMillisecondsSinceEpoch(at));
    if (age >= lifetime || age < const Duration(minutes: -5)) {
      clear();
      return null;
    }
    return code.value;
  }

  /// The code to open the join screen with, once per start: going back from
  /// it must not bring it up again.
  static String? takeForRedirect() {
    if (!enabled || _offered) return null;
    final pending = code;
    if (pending != null) _offered = true;
    return pending;
  }

  /// The join screen is showing: nothing else needs to open it.
  static void markOffered() => _offered = true;

  static void clear() {
    if (_prefs case final prefs?) {
      unawaited(prefs.remove(codeKey));
      unawaited(prefs.remove(timeKey));
    }
  }

  /// Test reset.
  static void reset() {
    Auth.user.removeListener(_onUser);
    _prefs = null;
    _offered = false;
    enabled = false;
    now = DateTime.now;
  }
}
