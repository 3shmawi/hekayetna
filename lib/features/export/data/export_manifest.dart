/// What the archive says about its stories: `stories.json` and `README.txt`.
/// Pure. No ids, emails, storage paths, links or codes ever go in.
library;

import 'dart:convert';

import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/domain/story_topics.dart';
import 'package:family_stories/l10n/l10n.dart';

const int exportFormatVersion = 1;

/// Builds the text files of one export.
class ExportManifest {
  ExportManifest({
    required this.l10n,
    required this.familyName,
    required this.exportedAt,
    required List<Person> people,
    required List<FamilyMember> members,
  }) : _people = {for (final p in people) p.id: p.fullName},
       _members = {
         for (final m in members)
           if (m.displayName.trim().isNotEmpty) m.userId: m.displayName,
       };

  final AppLocalizations l10n;
  final String familyName;
  final DateTime exportedAt;
  final Map<String, String> _people;
  final Map<String, String> _members;

  List<String> _names(List<String> ids) => [for (final id in ids) ?_people[id]];

  Map<String, Object?> _story(Story story, String? audioFile) => {
    'title': story.title,
    'narrators': _names(story.narratorIds),
    'people': _names(story.peopleIds),
    'approximate_date': {
      'label': story.approxDateLabel,
      'year': story.approxYear,
    },
    'topic': story.topic == null
        ? null
        : {'key': story.topic, 'label': topicLabel(l10n, story.topic!)},
    'visibility': switch (story.visibility) {
      StoryVisibility.private => l10n.visibilityOnlyMe,
      StoryVisibility.selected => l10n.visibilitySelectedPeople,
      StoryVisibility.family => l10n.visibilityWholeFamily,
    },
    'recorded_at': story.createdAt.toUtc().toIso8601String(),
    'duration_seconds': story.durationSeconds,
    'recorded_by': _members[story.createdBy],
    'description': story.description,
    'audio_file': audioFile,
    'missing': audioFile == null,
  };

  /// [entries] pairs each story with its file in the archive, null when it
  /// is missing.
  String json(List<(Story, String?)> entries) =>
      const JsonEncoder.withIndent('  ').convert({
        'version': exportFormatVersion,
        'exported_at': exportedAt.toUtc().toIso8601String(),
        'family_name': familyName,
        'stories': [for (final (story, file) in entries) _story(story, file)],
      });

  String readme(List<(Story, String?)> entries) {
    final date = exportedAt.toIso8601String().substring(0, 10);
    final missing = [
      for (final (story, file) in entries)
        if (file == null) '- ${story.title}',
    ];
    return [
      l10n.exportReadmeIntro(familyName, date),
      '',
      l10n.exportReadmeContents,
      l10n.exportPrivacy,
      if (missing.isNotEmpty) ...['', l10n.exportReadmeMissing, ...missing],
      '',
    ].join('\n');
  }
}
