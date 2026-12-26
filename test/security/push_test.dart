import 'dart:io';

import 'package:family_stories/core/push/push_client.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/features/push/domain/push_message.dart';
import 'package:flutter_test/flutter_test.dart';

/// Push (spec 17): a payload can't choose where the app goes, the webhook
/// function can't be called without its secret, and no build has a push SDK
/// or entitlement until the owner's setup is done.
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('a payload only ever gives a story id', () {
    final message = PushMessage.parse({
      'type': 'new_story',
      'story_id': '0f8b2c9a-1111-4222-8333-abcdefabcdef',
      'route': AppRoutes.account,
      'deeplink': 'familystories://auth-callback#access_token=x',
    });
    expect(
      AppRoutes.storyDetail(message!.storyId!),
      '/stories/0f8b2c9a-1111-4222-8333-abcdefabcdef',
    );
  });

  test('the default push client is off', () {
    expect(const NoPushClient().isAvailable, isFalse);
  });

  test('only the two server-called functions skip the platform JWT check, '
      'and each checks its own secret', () {
    const secretHeaders = {
      'notify': 'x-notify-secret',
      'transcribe-story': 'x-transcribe-secret',
    };
    final config = read('supabase/config.toml');
    final off = RegExp(
      r'^\[functions\.([\w-]+)\]\s*\nverify_jwt = false',
      multiLine: true,
    ).allMatches(config).map((m) => m.group(1));
    expect(off, secretHeaders.keys);
    expect(
      RegExp('verify_jwt = false').allMatches(config),
      hasLength(secretHeaders.length),
    );
    for (final MapEntry(key: name, value: header) in secretHeaders.entries) {
      final logic = read('supabase/functions/$name/logic.ts');
      expect(logic, contains(header), reason: name);
      expect(logic, contains('await sameSecret('), reason: name);
    }
  });

  test('the function logs no values', () {
    for (final file in Directory(
      'supabase/functions/notify',
    ).listSync().whereType<File>().where((f) => !f.path.endsWith('_test.ts'))) {
      final logged = RegExp(
        r'console\.\w+\(([^;]*)\);',
      ).allMatches(file.readAsStringSync()).map((m) => m.group(1));
      // Fixed words only.
      for (final argument in logged) {
        expect(argument, matches(RegExp(r'^"[^"$]*"$')), reason: file.path);
      }
    }
  });

  test('no push SDK and no push entitlement yet', () {
    expect(read('pubspec.yaml'), isNot(contains('firebase')));
    final entitlements = Directory('ios')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.entitlements'));
    for (final file in entitlements) {
      expect(file.readAsStringSync(), isNot(contains('aps-environment')));
    }
  });
}
