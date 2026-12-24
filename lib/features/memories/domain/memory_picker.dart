/// Spec 15: the memories of one day. Pure Dart; a day is a calendar day, held
/// as midnight UTC (see family/domain/remembrance.dart).
library;

import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/domain/remembrance.dart';
import 'package:family_stories/features/memories/domain/memory.dart';
import 'package:family_stories/features/memories/domain/memory_feedback.dart';
import 'package:family_stories/features/prompts/domain/prompt_logic.dart';
import 'package:family_stories/features/stories/data/models.dart';

const kMaxMemories = 5;

/// A story is "not heard yet" once it is older than this.
const kNotHeardAfter = Duration(days: 30);

/// Days before a birthday it already shows.
const kBirthdayAhead = 2;

/// Up to [limit] memories for [today] (the phone's local date), in the order
/// of spec 15's table, never two about the same story. [stories] must be what
/// the repository returned for this member. [finished] is null when the phone
/// keeps no listening history, and then nothing is "not heard".
List<Memory> pickMemories({
  required DateTime today,
  required List<Story> stories,
  required List<Person> persons,
  MemoryFeedback feedback = const MemoryFeedback(),
  Set<String>? finished,
  WeekQuestion? question,
  String? myUserId,
  String? myPersonId,
  int limit = kMaxMemories,
}) {
  final day = dateOnly(today);
  final picked = <Memory>[];
  final usedStories = <String>{};

  bool open(MemoryKind kind, String id) {
    final key = '${kind.slug}:$id';
    if (feedback.hidden.contains(key)) return false;
    // "Fewer like this": every other day, so half as often.
    return !feedback.isFewer(kind, day) ||
        (_dayNumber(day) + stableHash(key)).isEven;
  }

  void add(Memory memory) {
    if (picked.length >= limit) return;
    final story = memory.story;
    if (story != null && !usedStories.add(story.id)) return;
    picked.add(memory);
  }

  Story? firstOpen(List<Story> list) {
    for (final s in _newestFirst(list)) {
      if (!usedStories.contains(s.id)) return s;
    }
    return null;
  }

  // ignore_for_file: cascade_invocations -- one block per kind
  // Anniversaries, the very day first.
  final anniversaries = [
    for (final p in persons)
      if (p.deathDate case final date?)
        if (anniversaryOn(date, day) case final anniversary?)
          (person: p, anniversary: anniversary),
  ];
  anniversaries.sort(
    (a, b) => a.anniversary.isToday == b.anniversary.isToday
        ? a.person.id.compareTo(b.person.id)
        : (a.anniversary.isToday ? -1 : 1),
  );
  for (final (:person, :anniversary) in anniversaries) {
    if (!open(MemoryKind.anniversary, person.id)) continue;
    final story =
        firstOpen(voiceOf(person.id, stories)) ??
        firstOpen(memoriesOf(person.id, stories));
    if (story == null) continue;
    add(
      Memory(
        kind: MemoryKind.anniversary,
        id: person.id,
        person: person,
        story: story,
        years: anniversary.years,
        isDay: anniversary.isToday,
        passed: true,
      ),
    );
  }

  // Birthdays, the nearest first.
  final birthdays = [
    for (final p in persons)
      if (p.birthDate case final date?)
        if (daysToBirthday(date, day) case final days?
            when days <= kBirthdayAhead)
          (person: p, days: days),
  ];
  birthdays.sort(
    (a, b) =>
        a.days == b.days ? a.person.id.compareTo(b.person.id) : a.days - b.days,
  );
  for (final (:person, :days) in birthdays) {
    if (!open(MemoryKind.birthday, person.id)) continue;
    final passed = isRemembered(person);
    // Their voice for someone who passed; a nudge to record for the living
    // (never about yourself).
    final story = passed ? firstOpen(voiceOf(person.id, stories)) : null;
    if (passed ? story == null : person.id == myPersonId) continue;
    add(
      Memory(
        kind: MemoryKind.birthday,
        id: person.id,
        person: person,
        story: story,
        isDay: days == 0,
        passed: passed,
      ),
    );
  }

  // Told on this day, years ago: the most recent year first.
  final onThisDay = [
    for (final s in stories)
      if (_yearsAgoToday(dateOnly(s.createdAt.toLocal()), day)
          case final years?)
        (story: s, years: years),
  ]..sort((a, b) => _byYears(a.years, a.story, b.years, b.story));
  for (final (:story, :years) in onThisDay) {
    if (!open(MemoryKind.onThisDay, story.id)) continue;
    add(
      Memory(
        kind: MemoryKind.onThisDay,
        id: story.id,
        story: story,
        years: years,
      ),
    );
  }

  // A story about 25, 50, 75… years ago, once a year on the story's own day.
  final round = [
    for (final s in stories)
      if (s.approxYear case final year?)
        if (day.year - year >= 25 &&
            (day.year - year) % 25 == 0 &&
            aboutThisTimeDay(s.id, day.year) == day)
          (story: s, years: day.year - year),
  ]..sort((a, b) => _byYears(a.years, a.story, b.years, b.story));
  for (final (:story, :years) in round) {
    if (!open(MemoryKind.toldAboutThisTime, story.id)) continue;
    add(
      Memory(
        kind: MemoryKind.toldAboutThisTime,
        id: story.id,
        story: story,
        years: years,
      ),
    );
  }

  // At most one a week: one weekday of each ISO week, no stored state.
  if (finished != null && day.weekday == notHeardWeekday(day)) {
    for (final s in _newestFirst(stories)) {
      if (s.visibility != StoryVisibility.family ||
          s.createdBy == myUserId ||
          finished.contains(s.id) ||
          usedStories.contains(s.id) ||
          day.difference(dateOnly(s.createdAt.toLocal())) <= kNotHeardAfter ||
          !open(MemoryKind.notHeard, s.id)) {
        continue;
      }
      add(Memory(kind: MemoryKind.notHeard, id: s.id, story: s));
      break;
    }
  }

  // The question of the week, on its day: Monday, when the ISO week starts.
  if (question != null &&
      day.weekday == DateTime.monday &&
      open(MemoryKind.question, question.prompt.id)) {
    add(
      Memory(
        kind: MemoryKind.question,
        id: question.prompt.id,
        person: question.person,
        question: question,
      ),
    );
  }
  return picked;
}

/// The one day of [year] on which a story is "about this time": taken from its
/// id, so it is the same on every phone. (Not the day it was recorded: that is
/// already "on this day".)
DateTime aboutThisTimeDay(String storyId, int year) =>
    DateTime.utc(year, 1, 1 + stableHash(storyId) % 365);

/// The weekday (1 to 7) of [day]'s ISO week that may bring a story not heard.
int notHeardWeekday(DateTime day) => stableHash(weekKey(day)) % 7 + 1;

/// Days from [today] to the next birthday, or null before the birth. 29
/// February is marked on 28 February in common years.
int? daysToBirthday(DateTime birth, DateTime today) {
  final day = dateOnly(today);
  for (final year in [day.year, day.year + 1]) {
    final next = _inYear(birth, year);
    final days = next.difference(day).inDays;
    if (days >= 0 && year > birth.year) return days;
  }
  return null;
}

DateTime _inYear(DateTime date, int year) {
  final leapDay = date.month == 2 && date.day == 29;
  final isLeap = DateTime.utc(year, 2, 29).month == 2;
  return DateTime.utc(year, date.month, leapDay && !isLeap ? 28 : date.day);
}

bool _sameMonthDay(DateTime date, DateTime day) =>
    _inYear(date, day.year) == day;

int? _yearsAgoToday(DateTime date, DateTime day) =>
    day.year > date.year && _sameMonthDay(date, day)
    ? day.year - date.year
    : null;

int _dayNumber(DateTime day) =>
    day.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;

int _byYears(int a, Story x, int b, Story y) =>
    a == b ? x.id.compareTo(y.id) : a - b;

List<Story> _newestFirst(List<Story> stories) => [...stories]
  ..sort(
    (a, b) => a.createdAt == b.createdAt
        ? a.id.compareTo(b.id)
        : b.createdAt.compareTo(a.createdAt),
  );
