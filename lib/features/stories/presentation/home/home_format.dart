import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/domain/story_topics.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// "Today", "Yesterday", a weekday within the last week, else "Nov 12".
/// Arabic gets Arabic-Indic digits.
String homeWhen(BuildContext context, DateTime created, DateTime now) {
  final s = context.l10n;
  final locale = Localizations.localeOf(context);
  final day = DateTime(created.year, created.month, created.day);
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(day).inDays;
  final text = switch (diff) {
    <= 0 => s.homeToday,
    1 => s.homeYesterday,
    < 7 => DateFormat.EEEE(locale.toString()).format(created),
    _ => DateFormat.MMMd(locale.toString()).format(created),
  };
  return localizedDigits(text, locale);
}

/// "Today · Ramadan": when, then the topic when the story has one.
String homeSubtitle(BuildContext context, Story story, DateTime now) {
  final when = homeWhen(context, story.createdAt, now);
  final topic = story.topic;
  return topic == null ? when : '$when · ${topicLabel(context.l10n, topic)}';
}

/// "4:51" or "1:07:45" in the locale's digits.
String homeDuration(BuildContext context, int seconds) =>
    localizedDigits(formatClock(seconds), Localizations.localeOf(context));

/// The first letter of [name], uppercased, or "?" when empty.
String nameInitial(String name) {
  final trimmed = name.trim();
  return trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();
}
