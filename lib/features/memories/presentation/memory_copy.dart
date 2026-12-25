import 'package:family_stories/core/ui/localized_digits.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/memories/domain/memory.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/widgets.dart';

/// The words of one card.
typedef MemoryCardData = ({
  Memory memory,
  String kind,
  String title,
  String? narrator,

  /// The button records instead of playing.
  bool record,
  String semanticLabel,
});

String? _narratorOf(Memory memory, Map<String, String> names) => memory
    .story
    ?.narratorIds
    .map((id) => names[id])
    .whereType<String>()
    .firstOrNull;

String _gender(Person? person) => person?.gender?.name ?? 'other';

MemoryCardData memoryCard(
  AppLocalizations s,
  Locale locale,
  Memory memory,
  Map<String, String> names,
) {
  final name = memory.person?.fullName ?? '';
  final years = memory.years ?? 0;
  final count = localizedDigits('$years', locale);
  final kind = switch (memory.kind) {
    MemoryKind.anniversary => s.memoryAnniversary(name),
    MemoryKind.birthday =>
      memory.passed ? s.memoryBirthdayPassed(name) : s.memoryBirthday(name),
    MemoryKind.onThisDay => s.memoryYearsToday(years, count),
    MemoryKind.toldAboutThisTime => s.memoryAboutYears(count),
    MemoryKind.notHeard => s.memoryNotHeard,
    MemoryKind.question => s.memoryQuestion,
  };
  final title =
      memory.story?.title ??
      memory.question?.prompt.text(locale.languageCode).question ??
      s.memoryAskChildhood(_gender(memory.person));
  final narrator = _narratorOf(memory, names);
  final record = memory.story == null;
  return (
    memory: memory,
    kind: kind,
    title: title,
    narrator: narrator,
    record: record,
    semanticLabel: record
        ? s.memoryRecordLabel(kind, title)
        : narrator == null
        ? s.memoryPlayLabelNoNarrator(kind, title)
        : s.memoryPlayLabel(kind, title, narrator),
  );
}

/// The notification's one line. No name, title or anything personal unless
/// [withNames].
String reminderBody(
  AppLocalizations s,
  Locale locale,
  Memory memory,
  Map<String, String> names, {
  required bool withNames,
}) {
  final years = memory.years ?? 0;
  final count = localizedDigits('$years', locale);
  final person = memory.person?.fullName;
  final name = !withNames ? null : person ?? _narratorOf(memory, names);
  return switch (memory.kind) {
    MemoryKind.anniversary =>
      name == null ? s.reminderAnniversary : s.reminderAnniversaryNamed(name),
    MemoryKind.birthday when memory.passed =>
      name == null
          ? s.reminderBirthdayPassed
          : s.reminderBirthdayPassedNamed(name),
    MemoryKind.birthday =>
      name == null ? s.reminderBirthday : s.reminderBirthdayNamed(name),
    MemoryKind.onThisDay =>
      name == null
          ? s.reminderYearsAgo(years, count)
          : s.reminderYearsAgoNamed(name, years, count),
    MemoryKind.toldAboutThisTime =>
      name == null ? s.reminderAbout(count) : s.reminderAboutNamed(name, count),
    MemoryKind.notHeard =>
      name == null ? s.reminderNotHeard : s.reminderNotHeardNamed(name),
    MemoryKind.question =>
      name == null ? s.reminderQuestion : s.reminderQuestionNamed(name),
  };
}
