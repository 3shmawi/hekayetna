import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/safety/data/safety_repository.dart';
import 'package:family_stories/features/safety/data/supabase_safety_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../helpers/fake_postgrest.dart';

class _Client extends Mock implements SupabaseClient {}

class _Auth extends Mock implements GoTrueClient {}

void main() {
  late FakeWorld world;
  late SupabaseSafetyRepository repo;

  setUp(() {
    world = FakeWorld();
    final client = _Client();
    final auth = _Auth();
    when(() => client.from(any())).thenAnswer(
      (i) => FakeTable(i.positionalArguments.first as String, world),
    );
    when(() => client.auth).thenReturn(auth);
    when(() => auth.currentUser).thenReturn(
      const User(
        id: 'u1',
        appMetadata: {},
        userMetadata: {},
        aud: 'authenticated',
        createdAt: '2026-01-01T00:00:00Z',
      ),
    );
    when(
      () => client.rpc<dynamic>(any(), params: any(named: 'params')),
    ).thenAnswer((i) {
      final name = i.positionalArguments.first as String;
      final call = Call('rpc:$name', 'rpc', [i.namedArguments[#params]]);
      world.calls.add(call);
      return FakeQuery<dynamic>(call, world);
    });
    repo = SupabaseSafetyRepository(client);
  });

  Future<Result<void>> report(String note) => repo.reportContent(
    type: ReportTarget.story,
    targetId: 's1',
    reason: ReportReason.childSafety,
    note: note,
  );

  Map<String, dynamic> params() =>
      world.on('rpc:report_content', 'rpc').single.args.single!
          as Map<String, dynamic>;

  test('sends the wire names, with a hostile note as plain text', () async {
    const note = "  '; drop table reports; <script> \u202E  ";
    expect(await report(note), isA<Success<void>>());
    expect(params(), {
      'p_type': 'story',
      'p_target': 's1',
      'p_reason': 'child_safety',
      'p_note': note.trim(),
    });
  });

  test('an empty note is sent as null', () async {
    await report('   \n ');
    expect(params()['p_note'], isNull);
  });

  test('a note over 500 characters never leaves the phone', () async {
    final result = await report('ا' * 501);
    expect((result as Failed<void>).failure, isA<ValidationFailure>());
    expect(world.calls, isEmpty);
    expect(await report('ا' * 500), isA<Success<void>>());
  });

  test('lists the hidden members', () async {
    world.responses['member_blocks.select'] = [
      {'blocked_user_id': 'u2'},
    ];
    expect(await repo.hiddenMembers().unwrap(), {'u2'});
  });

  test('hiding twice is a success', () async {
    world.responses['member_blocks.insert'] = const PostgrestException(
      message: 'duplicate',
      code: '23505',
    );
    expect(await repo.hideMember('u2'), isA<Success<void>>());
    expect(world.on('member_blocks', 'insert').single.args.single, {
      'user_id': 'u1',
      'blocked_user_id': 'u2',
    });
  });

  test('showing deletes only my row for them', () async {
    expect(await repo.showMember('u2'), isA<Success<void>>());
    expect(world.on('member_blocks', 'delete').single.chain, [
      'eq(user_id,u1)',
      'eq(blocked_user_id,u2)',
    ]);
  });
}
