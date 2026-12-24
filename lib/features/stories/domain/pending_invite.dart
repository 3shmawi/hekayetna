import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:flutter/foundation.dart';

/// How long an "invite someone to hear this" is remembered.
const Duration kPendingInviteLife = Duration(days: 30);

/// The most stories remembered at once; the oldest invites go first.
const int kPendingInviteMax = 20;

/// The phone's clock and the server's may differ; a member who joined this
/// long before the invite was surely already there.
const Duration _clockSlack = Duration(hours: 1);

/// "I invited someone to hear this story", kept on this phone only.
@immutable
class PendingInvite {
  const PendingInvite({
    required this.storyId,
    required this.spaceId,
    required this.createdAt,
    required this.invitedAt,
    required this.knownUserIds,
  });

  /// Throws on anything that is not a record.
  factory PendingInvite.fromJson(Map<String, dynamic> j) => PendingInvite(
    storyId: j['storyId'] as String,
    spaceId: j['spaceId'] as String,
    createdAt: DateTime.parse(j['createdAt'] as String),
    invitedAt: DateTime.parse(j['invitedAt'] as String),
    knownUserIds: {...(j['known'] as List).cast<String>()},
  );

  final String storyId;
  final String spaceId;

  /// The first invite for this story: whoever joins after it is new.
  final DateTime createdAt;

  /// The latest invite: the 30 days count from here.
  final DateTime invitedAt;

  /// Members who need no question: there at the first invite, already asked
  /// about, or able to hear the story.
  final Set<String> knownUserIds;

  PendingInvite copyWith({DateTime? invitedAt, Set<String>? knownUserIds}) =>
      PendingInvite(
        storyId: storyId,
        spaceId: spaceId,
        createdAt: createdAt,
        invitedAt: invitedAt ?? this.invitedAt,
        knownUserIds: knownUserIds ?? this.knownUserIds,
      );

  Map<String, dynamic> toJson() => {
    'storyId': storyId,
    'spaceId': spaceId,
    'createdAt': createdAt.toIso8601String(),
    'invitedAt': invitedAt.toIso8601String(),
    'known': [...knownUserIds],
  };
}

/// [records] with a new invite for [storyId]. Inviting again for the same
/// story keeps who is known (so a waiting question stays) and starts the 30
/// days again.
List<PendingInvite> addInvite(
  List<PendingInvite> records, {
  required String storyId,
  required String spaceId,
  required Set<String> memberUserIds,
  required DateTime now,
}) {
  final old = records
      .where(
        (r) =>
            r.storyId == storyId &&
            r.spaceId == spaceId &&
            now.difference(r.invitedAt) < kPendingInviteLife,
      )
      .firstOrNull;
  final next = [
    for (final r in records)
      if (r.storyId != storyId) r,
    old?.copyWith(invitedAt: now) ??
        PendingInvite(
          storyId: storyId,
          spaceId: spaceId,
          createdAt: now,
          invitedAt: now,
          knownUserIds: memberUserIds,
        ),
  ]..sort((a, b) => a.invitedAt.compareTo(b.invitedAt));
  return next.length <= kPendingInviteMax
      ? next
      : next.sublist(next.length - kPendingInviteMax);
}

/// "[member] joined. Let them hear [story]?"
@immutable
class ShareSuggestion {
  const ShareSuggestion({required this.story, required this.member});

  final Story story;
  final FamilyMember member;
}

/// What is still to remember and what to ask, oldest invite first.
typedef InviteReview = ({
  List<PendingInvite> records,
  List<ShareSuggestion> suggestions,
});

/// Pure. Drops records of another family, expired ones and those whose story
/// is gone or not [userId]'s. A new member who can hear the story already is
/// marked known without asking.
InviteReview reviewInvites({
  required List<PendingInvite> records,
  required String spaceId,
  required String userId,
  required List<FamilyMember> members,
  required List<Story> stories,
  required DateTime now,
}) {
  final byId = {for (final s in stories) s.id: s};
  final kept = <PendingInvite>[];
  final suggestions = <ShareSuggestion>[];
  final ordered = [...records]
    ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  for (final record in ordered) {
    final story = byId[record.storyId];
    if (record.spaceId != spaceId ||
        now.difference(record.invitedAt) >= kPendingInviteLife ||
        story == null ||
        story.spaceId != spaceId ||
        story.createdBy != userId) {
      continue;
    }
    final known = {...record.knownUserIds};
    for (final member in members) {
      if (member.userId == userId || known.contains(member.userId)) continue;
      final joined = member.joinedAt;
      final wasThere =
          joined != null &&
          joined.isBefore(record.createdAt.subtract(_clockSlack));
      // Spec 16: a family story counts as heard, never widened here.
      if (wasThere ||
          story.visibility == StoryVisibility.family ||
          story.recipientUserIds.contains(member.userId)) {
        known.add(member.userId);
      } else {
        suggestions.add(ShareSuggestion(story: story, member: member));
      }
    }
    kept.add(
      known.length == record.knownUserIds.length
          ? record
          : record.copyWith(knownUserIds: known),
    );
  }
  return (records: kept, suggestions: suggestions);
}
