import 'dart:async';

import 'package:family_stories/core/network/result.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The rules a member accepts before their first contribution (spec 19).
abstract final class Terms {
  /// Raise it when the rules change: everyone is asked again.
  static const version = 1;
}

/// Tells the server which version a member accepted.
abstract class TermsRemote {
  Future<Result<void>> send(String userId, int version);
}

/// The answer, kept on the phone per account and version (so it works
/// offline), then sent once. A failed send stays silent and is repeated at
/// the next start.
class TermsStore {
  TermsStore({
    this.remote,
    this.version = Terms.version,
    Future<SharedPreferences> Function()? preferences,
  }) : _preferences = preferences ?? SharedPreferences.getInstance;

  /// Null without a backend.
  final TermsRemote? remote;
  final int version;
  final Future<SharedPreferences> Function() _preferences;

  String _acceptedKey(String userId) => 'terms.accepted.$version.$userId';
  String _sentKey(String userId) => 'terms.sent.$version.$userId';

  Future<bool> isAccepted(String userId) async {
    try {
      return (await _preferences()).getBool(_acceptedKey(userId)) ?? false;
    } on Object {
      return false; // unreadable: ask again
    }
  }

  /// Saves on the phone first, then sends without holding up the member.
  Future<void> accept(String userId) async {
    await (await _preferences()).setBool(_acceptedKey(userId), true);
    unawaited(sendPending(userId));
  }

  /// Sends an accepted answer the server doesn't have yet.
  Future<void> sendPending(String userId) async {
    final remote = this.remote;
    if (remote == null) return;
    try {
      final prefs = await _preferences();
      if (!(prefs.getBool(_acceptedKey(userId)) ?? false)) return;
      if (prefs.getBool(_sentKey(userId)) ?? false) return;
      if (await remote.send(userId, version) is Success<void>) {
        await prefs.setBool(_sentKey(userId), true);
      }
    } on Object {
      // Tried again at the next start.
    }
  }
}
