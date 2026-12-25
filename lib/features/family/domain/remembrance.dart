/// Spec 09: who is remembered, and when the family's anniversary card shows.
/// Pure Dart. A "date" here is a calendar day: it is held as midnight UTC and
/// read back by its parts, so no time zone can ever move it to another day.
library;

import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/models.dart';

/// Days before and after the date of passing the card still shows.
const kAnniversaryWindowDays = 3;

/// `2021-02-28` → that day, or null when [text] is not a real date.
DateTime? parseDateOnly(String? text) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(text ?? '');
  if (match == null) return null;
  final y = int.parse(match[1]!);
  final m = int.parse(match[2]!);
  final d = int.parse(match[3]!);
  final date = DateTime.utc(y, m, d);
  // DateTime rolls 30 February over to March; that is not what was written.
  return date.month == m && date.day == d ? date : null;
}

/// The day of [date] as `yyyy-MM-dd`, the database's `date`.
String? formatDateOnly(DateTime? date) => date == null
    ? null
    : '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';

/// The calendar day of [moment] as the phone's clock reads it.
DateTime dateOnly(DateTime moment) =>
    DateTime.utc(moment.year, moment.month, moment.day);

/// A date of passing, exact or approximate, makes a person remembered.
bool isRemembered(Person person) =>
    person.deathDate != null ||
    (person.approxDeathDate?.trim().isNotEmpty ?? false);

/// One year's anniversary: `years` since the passing (at least 1), and
/// whether it is the very day rather than one of the days around it.
typedef Anniversary = ({int years, bool isToday});

/// The anniversary of [deathDate] that [today] (the phone's local date) is
/// within [kAnniversaryWindowDays] of, else null. 29 February is marked on
/// 28 February in common years. The first year has none until a year passed.
Anniversary? anniversaryOn(DateTime deathDate, DateTime today) {
  final day = dateOnly(today);
  // Last year's, this year's and next year's: the window may cross New Year.
  for (final year in [day.year - 1, day.year, day.year + 1]) {
    final years = year - deathDate.year;
    if (years < 1) continue;
    final leapDay = deathDate.month == 2 && deathDate.day == 29;
    final dayOfMonth = leapDay && !_isLeap(year) ? 28 : deathDate.day;
    final diff = day
        .difference(DateTime.utc(year, deathDate.month, dayOfMonth))
        .inDays;
    if (diff.abs() <= kAnniversaryWindowDays) {
      return (years: years, isToday: diff == 0);
    }
  }
  return null;
}

/// The stories [personId] tells themselves, of the ones the member can hear.
List<Story> voiceOf(String personId, List<Story> stories) => [
  for (final s in stories)
    if (s.narratorIds.contains(personId)) s,
];

/// The stories others tell about [personId].
List<Story> memoriesOf(String personId, List<Story> stories) => [
  for (final s in stories)
    if (s.peopleIds.contains(personId) && !s.narratorIds.contains(personId)) s,
];

/// One card of the feed: whose, which anniversary, and their stories.
typedef FeedAnniversary = ({
  Person person,
  Anniversary anniversary,
  List<Story> voice,
});

/// The cards the feed shows [today]: people whose exact date of passing is in
/// the window and whose voice the member can hear. [stories] must be what the
/// repository returned for this member.
List<FeedAnniversary> feedAnniversaries(
  List<Person> persons,
  List<Story> stories,
  DateTime today,
) => [
  for (final person in persons)
    if (person.deathDate case final date?)
      if (anniversaryOn(date, today) case final anniversary?)
        if (voiceOf(person.id, stories) case final voice when voice.isNotEmpty)
          (person: person, anniversary: anniversary, voice: voice),
];

bool _isLeap(int year) => year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);
