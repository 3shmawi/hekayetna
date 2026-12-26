import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/features/push/data/push_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_push.dart';

void main() {
  late FakePushClient client;
  late FakePushTokens server;
  late PushService service;
  late SharedPreferences prefs;

  PushService start() => PushService(
    client: client,
    remote: server,
    platform: 'ios',
    timeout: const Duration(milliseconds: 20),
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    client = FakePushClient();
    server = FakePushTokens();
    service = start();
  });

  Future<void> sync(
    String? userId, {
    bool? wanted = true,
    String locale = 'en',
    bool showNames = false,
    String? refreshed,
  }) => service.sync(
    userId: userId,
    wanted: wanted,
    locale: locale,
    showNames: showNames,
    refreshed: refreshed,
  );

  group('registering', () {
    test('once, then only when something changes', () async {
      await sync('a');
      await sync('a');
      expect(server.log, ['register token-1']);

      await sync('a', locale: 'ar');
      await sync('a', locale: 'ar', showNames: true);

      expect(server.log, hasLength(3));
      expect(server.rows['token-1'], (
        locale: 'ar',
        showNames: true,
        platform: 'ios',
      ));
      expect(prefs.getString(PushService.tokenKey), 'token-1');
    });

    test('again in a new run, in case the server dropped it', () async {
      await sync('a');
      service = start();
      await sync('a');
      expect(server.log, ['register token-1', 'register token-1']);
    });

    test('a new token replaces the old one', () async {
      await sync('a');
      await sync('a', refreshed: 'token-new');
      expect(server.rows.keys, ['token-new']);
      expect(prefs.getString(PushService.tokenKey), 'token-new');
    });

    test('nothing without a token, or while permission is unknown', () async {
      await sync('a', wanted: null);
      client.current = null;
      await sync('a');
      expect(server.log, isEmpty);
    });

    test(
      'switched off or not allowed: removed and the token deleted',
      () async {
        await sync('a');
        await sync('a', wanted: false);
        expect(server.rows, isEmpty);
        expect(client.log, contains('delete'));
        expect(prefs.getString(PushService.tokenKey), isNull);
      },
    );

    test('a server that is down is tried again next time', () async {
      server.offline = true;
      await sync('a');
      server.offline = false;
      await sync('a');
      expect(server.rows.keys, ['token-1']);
    });
  });

  group('sign-out', () {
    test('removes this phone before the session ends', () async {
      await sync('a');
      await service.release();
      expect(server.rows, isEmpty);
      expect(client.log, contains('delete'));
      expect(prefs.getString(PushService.tokenKey), isNull);
      expect(prefs.getBool(PushService.forgetKey), isNull);
    });

    test('does not register the member who is leaving again', () async {
      await sync('a');
      await service.release();
      await sync('a');
      expect(server.rows, isEmpty);

      await sync(null);
      await sync('a');
      expect(server.rows, hasLength(1));
    });

    test('offline: does not hang, and the token is deleted later', () async {
      await sync('a');
      server.hang = true;
      client.offline = true;

      await service.release().timeout(const Duration(seconds: 2));

      expect(prefs.getBool(PushService.forgetKey), isTrue);
      client.offline = false;
      service = start();
      await sync(null);
      expect(client.current, 'token-2');
      expect(prefs.getBool(PushService.forgetKey), isNull);
    });

    test('another account on the same phone takes the token over', () async {
      await sync('a');
      server.offline = true;
      client.offline = true;
      await service.release();
      server.offline = false;

      await sync(null);
      await sync('b', locale: 'ar');

      // The token could not be deleted, so registering moves it.
      expect(server.rows['token-1']?.locale, 'ar');
      expect(prefs.getBool(PushService.forgetKey), isNull);
    });

    test('a session that ended elsewhere deletes the token', () async {
      await sync('a');
      await sync(null);
      expect(client.log, contains('delete'));
      expect(prefs.getString(PushService.tokenKey), isNull);
    });

    test('with nothing registered calls nothing', () async {
      await service.release();
      await sync(null);
      expect(server.log, isEmpty);
      expect(client.log, isEmpty);
    });
  });

  test('the phone leaves the list before the local data is wiped', () async {
    final order = <String>[];
    Auth.releaseDevice = () async => order.add('push');
    Auth.beforeSignOut = () async => order.add('wipe');
    addTearDown(() => Auth.releaseDevice = Auth.beforeSignOut = null);

    await Auth.leaving();

    expect(order, ['push', 'wipe']);
  });
}
