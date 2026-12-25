import 'package:family_stories/features/stories/data/pending_invite_store.dart';
import 'package:family_stories/features/stories/data/recent_searches_store.dart';
import 'package:family_stories/features/stories/domain/pending_invite.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('PendingInviteStore', () {
    test('survives a restart and can be cleared', () async {
      final at = DateTime.utc(2026, 12, 10);
      final record = PendingInvite(
        storyId: '1',
        spaceId: 'sp',
        createdAt: at,
        invitedAt: at,
        knownUserIds: const {'me'},
      );

      await PendingInviteStore().write([record]);
      final read = await PendingInviteStore().read();

      expect(read.single.toJson(), record.toJson());
      await PendingInviteStore().clear();
      expect(await PendingInviteStore().read(), isEmpty);
    });

    test('unreadable data counts as nothing', () async {
      for (final junk in ['{', '"x"', '[1]', '[{"storyId":1}]']) {
        SharedPreferences.setMockInitialValues({PendingInviteStore.key: junk});

        expect(await PendingInviteStore().read(), isEmpty, reason: junk);
      }
    });
  });

  group('recent searches', () {
    test('newest first, at most 8, one per spelling', () async {
      final store = RecentSearchesStore();
      for (var i = 0; i < 12; i++) {
        await store.add('q$i');
      }
      await store.add('أسماء');
      final recents = await store.add('  اسماء ');

      expect(recents, hasLength(kRecentSearchesMax));
      expect(recents.first, 'اسماء');
      expect(recents, isNot(contains('أسماء')));
      expect(recents[1], 'q11');
    });

    test('remove one, then clear', () async {
      final store = RecentSearchesStore();
      await store.add('a');
      await store.add('b');

      expect(await store.remove('a'), ['b']);
      await store.clear();
      expect(await store.read(), isEmpty);
    });

    test('hostile input: empty, invisible, very long, regex-like', () {
      expect(addRecentSearch([], '   '), isEmpty);
      expect(addRecentSearch([], '\u200B\u200F\u202E'), isEmpty);
      expect(addRecentSearch([], 'x' * 5000).single, hasLength(100));
      expect(addRecentSearch([], '.*[(\u202E').single, '.*[(');
    });
  });
}
