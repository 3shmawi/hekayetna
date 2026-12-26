import 'dart:async';

import 'package:family_stories/core/push/push_client.dart';
import 'package:family_stories/features/push/data/push_tokens_remote.dart';

/// A push service in memory. [log] is every call in order.
class FakePushClient implements PushClient {
  FakePushClient({
    this.available = true,
    this.current = 'token-1',
    this.launch,
  });

  bool available;

  /// The phone's address; deleting it makes the next one new.
  String? current;
  Map<String, Object?>? launch;
  bool offline = false;
  final List<String> log = [];
  int _made = 1;

  final refreshes = StreamController<String>.broadcast();
  final shown = StreamController<Map<String, Object?>>.broadcast();
  final taps = StreamController<Map<String, Object?>>.broadcast();

  @override
  bool get isAvailable => available;

  @override
  Future<void> init() async => log.add('init');

  @override
  Future<String?> token() async {
    log.add('token');
    return current;
  }

  @override
  Stream<String> get tokenRefreshes => refreshes.stream;
  @override
  Stream<Map<String, Object?>> get foreground => shown.stream;
  @override
  Stream<Map<String, Object?>> get opened => taps.stream;

  @override
  Future<Map<String, Object?>?> launchMessage() async {
    log.add('launch');
    final message = launch;
    launch = null;
    return message;
  }

  @override
  Future<void> deleteToken() async {
    log.add('delete');
    if (offline) throw StateError('offline');
    current = 'token-${++_made}';
  }
}

/// The server's `push_tokens`, keyed by token like the table.
class FakePushTokens implements PushTokensRemote {
  final rows = <String, ({String locale, bool showNames, String platform})>{};
  final log = <String>[];
  bool offline = false;

  /// Calls never answer.
  bool hang = false;

  @override
  Future<void> register({
    required String token,
    required String platform,
    required String locale,
    required bool showNames,
  }) async {
    log.add('register $token');
    if (hang) await Completer<void>().future;
    if (offline) throw StateError('offline');
    rows[token] = (locale: locale, showNames: showNames, platform: platform);
  }

  @override
  Future<void> unregister(String token) async {
    log.add('unregister $token');
    if (hang) await Completer<void>().future;
    if (offline) throw StateError('offline');
    rows.remove(token);
  }
}
