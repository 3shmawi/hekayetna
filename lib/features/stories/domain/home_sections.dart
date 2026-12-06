import 'package:family_stories/features/stories/data/models.dart';
import 'package:flutter/foundation.dart';

/// How Home splits the stories: "New since your last visit", "Earlier", and
/// who is on the people rail (spec 11, section 2). Pure Dart.
@immutable
class HomeSections {
  const HomeSections({
    required this.newStories,
    required this.earlier,
    required this.railNarratorIds,
    required this.narratorsWithNew,
    required this.newStoryIds,
  });

  /// Splits [stories] around [lastVisit]. A `null` [lastVisit] (first visit)
  /// means nothing is new. [narratorId] keeps only that person's stories in
  /// the two lists; the rail is always built from every story.
  factory HomeSections.build({
    required List<Story> stories,
    required DateTime? lastVisit,
    String? narratorId,
  }) {
    final sorted = [...stories]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    bool isNew(Story s) => lastVisit != null && s.createdAt.isAfter(lastVisit);

    final railIds = <String>[];
    final withNew = <String>{};
    for (final s in sorted) {
      for (final id in s.narratorIds) {
        if (!railIds.contains(id)) railIds.add(id);
        if (isNew(s)) withNew.add(id);
      }
    }
    final shown = narratorId == null
        ? sorted
        : [
            for (final s in sorted)
              if (s.narratorIds.contains(narratorId)) s,
          ];
    return HomeSections(
      newStories: [
        for (final s in shown)
          if (isNew(s)) s,
      ],
      earlier: [
        for (final s in shown)
          if (!isNew(s)) s,
      ],
      railNarratorIds: railIds,
      narratorsWithNew: withNew,
      newStoryIds: {
        for (final s in sorted)
          if (isNew(s)) s.id,
      },
    );
  }

  /// Created after the last visit, newest first.
  final List<Story> newStories;

  /// Everything else, newest first.
  final List<Story> earlier;

  /// Every narrator of any story, the one with the latest story first.
  final List<String> railNarratorIds;

  /// Narrators with at least one new story (they get the olive ring).
  final Set<String> narratorsWithNew;

  /// Ids of every new story, filtered or not.
  final Set<String> newStoryIds;
}
