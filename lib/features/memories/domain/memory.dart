import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/prompts/domain/interview_prompt.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:flutter/foundation.dart';

/// The kinds, in the order the picker offers them. [slug] is what goes in a
/// link, a notification payload, storage and analytics.
enum MemoryKind {
  anniversary('anniversary'),
  birthday('birthday'),
  onThisDay('on_this_day'),
  toldAboutThisTime('told_about_this_time'),
  notHeard('not_heard'),
  question('question');

  const MemoryKind(this.slug);
  final String slug;

  static MemoryKind? fromSlug(String? slug) {
    for (final kind in values) {
      if (kind.slug == slug) return kind;
    }
    return null;
  }

  /// Anniversaries and birthdays win a day's one notification.
  bool get wins => this == anniversary || this == birthday;
}

/// The question of the week, for one relative.
@immutable
class WeekQuestion {
  const WeekQuestion({required this.prompt, required this.person});

  final InterviewPrompt prompt;
  final Person person;
}

/// One thing to bring back today.
@immutable
class Memory {
  const Memory({
    required this.kind,
    required this.id,
    this.story,
    this.person,
    this.years,
    this.isDay = true,
    this.passed = false,
    this.question,
  });

  final MemoryKind kind;

  /// The story, person or question, depending on [kind].
  final String id;

  /// What plays; null for a nudge to record.
  final Story? story;

  /// Who the memory is about (anniversary, birthday, question).
  final Person? person;

  /// Years since (on this day, told about this time).
  final int? years;

  /// Whether today is the very day, not one of the days around it.
  final bool isDay;

  /// The person has passed: nothing asks them anything.
  final bool passed;

  final WeekQuestion? question;

  /// What hiding remembers.
  String get key => '${kind.slug}:$id';
}
