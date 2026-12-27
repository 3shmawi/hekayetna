import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/safety/data/supabase_safety_repository.dart';
import 'package:family_stories/features/safety/data/terms.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../helpers/fake_postgrest.dart';

class _Remote implements TermsRemote {
  bool offline = false;
  final sent = <(String, int)>[];

  @override
  Future<Result<void>> send(String userId, int version) async {
    if (offline) return const Failed(NetworkFailure());
    sent.add((userId, version));
    return const Success(null);
  }
}

class _Client extends Mock implements SupabaseClient {}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('is remembered per account and per version', () async {
    final store = TermsStore();
    await store.accept('u1');

    expect(await store.isAccepted('u1'), isTrue);
    expect(await store.isAccepted('u2'), isFalse);
    expect(await TermsStore(version: 2).isAccepted('u1'), isFalse);
  });

  test('accepted offline is kept and sent later, once', () async {
    final remote = _Remote()..offline = true;
    final store = TermsStore(remote: remote);

    await store.accept('u1');
    await pumpEventQueue();
    expect(await store.isAccepted('u1'), isTrue);
    expect(remote.sent, isEmpty);

    remote.offline = false;
    await store.sendPending('u1');
    await store.sendPending('u1');
    expect(remote.sent, [('u1', Terms.version)]);
  });

  test('nothing is sent for someone who did not accept', () async {
    final remote = _Remote();
    await TermsStore(remote: remote).sendPending('u1');
    expect(remote.sent, isEmpty);
  });

  group('server', () {
    late FakeWorld world;
    late SupabaseTermsRemote remote;

    setUp(() {
      world = FakeWorld();
      final client = _Client();
      when(() => client.from(any())).thenAnswer(
        (i) => FakeTable(i.positionalArguments.first as String, world),
      );
      remote = SupabaseTermsRemote(client);
    });

    test('inserts the account and version', () async {
      expect(await remote.send('u1', 1), isA<Success<void>>());
      expect(world.on('terms_acceptances', 'insert').single.args.single, {
        'user_id': 'u1',
        'version': 1,
      });
    });

    test('already there (23505) is a success', () async {
      world.responses['terms_acceptances.insert'] = const PostgrestException(
        message: 'duplicate',
        code: '23505',
      );
      expect(await remote.send('u1', 1), isA<Success<void>>());
    });

    test('another error fails', () async {
      world.responses['terms_acceptances.insert'] = const PostgrestException(
        message: 'denied',
        code: '42501',
      );
      expect(await remote.send('u1', 1), isA<Failed<void>>());
    });
  });
}
