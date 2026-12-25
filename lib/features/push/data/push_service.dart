import 'dart:async';

import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/core/push/push_client.dart';
import 'package:family_stories/features/push/data/push_tokens_remote.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Keeps the server's list of phones right for this one (spec 17): registered
/// while the signed-in member wants notifications, gone before they sign out.
/// One job at a time; nothing here throws or holds up a sign-out for long.
class PushService {
  PushService({
    required this.client,
    required this.remote,
    required this.platform,
    Future<SharedPreferences> Function()? preferences,
    this.timeout = const Duration(seconds: 3),
  }) : _preferences = preferences ?? SharedPreferences.getInstance;

  final PushClient client;
  final PushTokensRemote remote;

  /// `ios` or `android`; null where there is no push.
  final String? platform;

  /// For each call to the server or the push service.
  final Duration timeout;

  final Future<SharedPreferences> Function() _preferences;

  /// The registered token, so it can be removed after a restart.
  static const tokenKey = 'push.token';

  /// Set when a sign-out couldn't reach anyone (offline): the token is
  /// deleted later, so the old account's news stops coming to this phone.
  static const forgetKey = 'push.forget';

  /// What the server was last told, in this run only: each start registers
  /// again, in case the server dropped the token.
  String? _registered;

  /// A member who is signing out is not registered again.
  String? _released;
  String? _userId;

  Future<void> _tail = Future.value();

  Future<void> _queue(Future<void> Function(SharedPreferences) job) =>
      _tail = _tail.then((_) async {
        try {
          await job(await _preferences());
        } on Object catch (error, stackTrace) {
          _report(error, stackTrace);
        }
      });

  static void _report(Object error, StackTrace stackTrace) {
    // The message can carry the token: the type only.
    unawaited(
      Monitoring.captureException(
        StateError('push failed: ${error.runtimeType}'),
        stackTrace,
      ),
    );
  }

  /// Runs [call]; false when it failed or took too long.
  Future<bool> _try(Future<void> Function() call) async {
    try {
      await call().timeout(timeout);
      return true;
    } on Object catch (error, stackTrace) {
      _report(error, stackTrace);
      return false;
    }
  }

  /// Makes the server match. [wanted] false removes this phone, null (the
  /// permission can't be read) changes nothing. [refreshed] is a new token
  /// the push service just handed out.
  Future<void> sync({
    required String? userId,
    required bool? wanted,
    required String locale,
    required bool showNames,
    String? refreshed,
  }) => _queue((prefs) async {
    if (userId != _released) _released = null;
    _userId = userId;
    if (prefs.getBool(forgetKey) ?? false) {
      if (await _try(client.deleteToken)) await prefs.remove(forgetKey);
    }
    final stored = prefs.getString(tokenKey);
    if (userId == null) {
      // The session ended without a sign-out here.
      if (stored == null) return;
      _registered = null;
      await prefs.remove(tokenKey);
      if (!await _try(client.deleteToken)) await prefs.setBool(forgetKey, true);
      return;
    }
    if (userId == _released || wanted == null) return;
    if (!wanted) {
      if (stored == null) return;
      _registered = null;
      final removed = await _try(() => remote.unregister(stored));
      final deleted = await _try(client.deleteToken);
      // Kept until one of them worked, so it is tried again.
      if (removed || deleted) await prefs.remove(tokenKey);
      return;
    }
    final system = platform;
    if (system == null) return;
    final token = refreshed ?? await client.token().timeout(timeout);
    if (token == null || token.isEmpty) return;
    final next = '$userId|$locale|$showNames|$token';
    if (next == _registered) return;
    if (stored != null && stored != token) {
      await _try(() => remote.unregister(stored));
    }
    // Written first: a sign-out must know it even if the answer is lost.
    await prefs.setString(tokenKey, token);
    final told = await _try(
      () => remote.register(
        token: token,
        platform: system,
        locale: locale,
        showNames: showNames,
      ),
    );
    if (!told) return;
    _registered = next;
    await prefs.remove(forgetKey);
  });

  /// Before the session ends: removes this phone, at the server and at the
  /// push service. Never fails, and gives up waiting after [timeout] twice.
  Future<void> release() {
    final leaving = _userId;
    _released = leaving;
    return _queue((prefs) async {
      _released = _userId;
      _registered = null;
      final stored = prefs.getString(tokenKey);
      if (stored == null) return;
      final removed = await _try(() => remote.unregister(stored));
      final deleted = await _try(client.deleteToken);
      await prefs.remove(tokenKey);
      if (!removed && !deleted) await prefs.setBool(forgetKey, true);
    }).timeout(timeout * 2, onTimeout: () {});
  }
}
