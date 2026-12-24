import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/domain/pending_invite.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime.utc(2026, 12, 10, 12);

Story _story(
  String id, {
  StoryVisibility visibility = StoryVisibility.private,
  String createdBy = 'me',
  List<String> recipients = const [],
  String spaceId = 'sp',
}) => Story(
  id: id,
  spaceId: spaceId,
  title: 'Story $id',
  visibility: visibility,
  audioPath: 'a/$id',
  durationSeconds: 10,
  createdBy: createdBy,
  createdAt: DateTime(2026),
  recipientUserIds: recipients,
);

FamilyMember _member(String userId, {DateTime? joinedAt}) => FamilyMember(
  id: 'm-$userId',
  userId: userId,
  displayName: userId,
  role: 'member',
  joinedAt: joinedAt,
);

PendingInvite _record(
  String storyId, {
  DateTime? createdAt,
  DateTime? invitedAt,
  Set<String> known = const {'me'},
  String spaceId = 'sp',
}) => PendingInvite(
  storyId: storyId,
  spaceId: spaceId,
  createdAt: createdAt ?? _now.subtract(const Duration(days: 2)),
  invitedAt: invitedAt ?? createdAt ?? _now.subtract(const Duration(days: 2)),
  knownUserIds: known,
);

InviteReview _review(
  List<PendingInvite> records, {
  required List<Story> stories,
  List<FamilyMember>? members,
  DateTime? now,
}) => reviewInvites(
  records: records,
  spaceId: 'sp',
  userId: 'me',
  members: members ?? [_member('me'), _member('nour')],
  stories: stories,
  now: now ?? _now,
);

void main() {
  group('reviewInvites', () {
    test('suggests a member who was not known', () {
      final review = _review([_record('1')], stories: [_story('1')]);

      expect(review.suggestions.single.member.userId, 'nour');
      expect(review.suggestions.single.story.id, '1');
      expect(review.records.single.knownUserIds, {'me'});
    });

    test('never suggests a known member or myself', () {
      final review = _review(
        [
          _record('1', known: {'nour'}),
        ],
        stories: [_story('1')],
      );

      expect(review.suggestions, isEmpty);
    });

    test('a member who joined before the invite is settled, not asked', () {
      final review = _review(
        [_record('1')],
        members: [_member('nour', joinedAt: DateTime.utc(2026, 11))],
        stories: [_story('1')],
      );

      expect(review.suggestions, isEmpty);
      expect(review.records.single.knownUserIds, contains('nour'));
    });

    test('a member who joined after the invite is asked about', () {
      final review = _review(
        [_record('1')],
        members: [_member('nour', joinedAt: _now)],
        stories: [_story('1')],
      );

      expect(review.suggestions, hasLength(1));
    });

    test('a family story or an existing listener resolves silently', () {
      for (final story in [
        _story('1', visibility: StoryVisibility.family),
        _story('1', visibility: StoryVisibility.selected, recipients: ['nour']),
      ]) {
        final review = _review([_record('1')], stories: [story]);

        expect(review.suggestions, isEmpty);
        expect(review.records.single.knownUserIds, contains('nour'));
      }
    });

    test('drops deleted, foreign, other-family and expired records', () {
      final review = _review(
        [
          _record('gone'),
          _record('theirs'),
          _record('other', spaceId: 'x'),
          _record('old', createdAt: _now.subtract(const Duration(days: 30))),
        ],
        stories: [
          _story('theirs', createdBy: 'them'),
          _story('other'),
          _story('old'),
        ],
      );

      expect(review.records, isEmpty);
      expect(review.suggestions, isEmpty);
    });

    test('oldest invite first, one question per story and person', () {
      final review = _review(
        [
          _record('new', createdAt: _now.subtract(const Duration(days: 1))),
          _record('old', createdAt: _now.subtract(const Duration(days: 5))),
        ],
        members: [_member('nour'), _member('omar')],
        stories: [_story('new'), _story('old')],
      );

      expect(
        [
          for (final s in review.suggestions)
            '${s.story.id}-${s.member.userId}',
        ],
        ['old-nour', 'old-omar', 'new-nour', 'new-omar'],
      );
    });
  });

  group('addInvite', () {
    List<PendingInvite> add(
      List<PendingInvite> records,
      String id, {
      Set<String> members = const {'me'},
      DateTime? now,
    }) => addInvite(
      records,
      storyId: id,
      spaceId: 'sp',
      memberUserIds: members,
      now: now ?? _now,
    );

    test('inviting again keeps who was known and renews the 30 days', () {
      final first = add([], '1');
      final later = _now.add(const Duration(days: 20));

      final again = add(first, '1', members: {'me', 'nour'}, now: later);

      expect(again.single.knownUserIds, {'me'});
      expect(again.single.createdAt, _now);
      expect(again.single.invitedAt, later);
    });

    test('keeps at most $kPendingInviteMax, dropping the oldest', () {
      var records = <PendingInvite>[];
      for (var i = 0; i < 25; i++) {
        records = add(records, '$i', now: _now.add(Duration(minutes: i)));
      }

      expect(records, hasLength(kPendingInviteMax));
      expect(records.first.storyId, '5');
      expect(records.last.storyId, '24');
    });
  });
}
