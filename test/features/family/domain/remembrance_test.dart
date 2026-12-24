import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/domain/remembrance.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/remembrance.dart';

DateTime _d(int y, int m, int d) => DateTime.utc(y, m, d);

void main() {
  group('anniversaryOn', () {
    // passing, today, years (null: no card), the very day
    final cases = <(String, DateTime, DateTime, int?, bool)>[
      ('the day', _d(2021, 6, 10), _d(2026, 6, 10), 5, true),
      ('3 days before', _d(2021, 6, 10), _d(2026, 6, 7), 5, false),
      ('3 days after', _d(2021, 6, 10), _d(2026, 6, 13), 5, false),
      ('4 days before', _d(2021, 6, 10), _d(2026, 6, 6), null, false),
      ('4 days after', _d(2021, 6, 10), _d(2026, 6, 14), null, false),
      (
        'the first year has none',
        _d(2026, 6, 10),
        _d(2026, 6, 10),
        null,
        false,
      ),
      ('nor the days after it', _d(2026, 6, 10), _d(2026, 6, 12), null, false),
      ('one year', _d(2025, 6, 10), _d(2026, 6, 10), 1, true),
      ('Jan 1 seen on Dec 30', _d(2021, 1, 1), _d(2026, 12, 30), 6, false),
      ('Dec 30 seen on Jan 2', _d(2021, 12, 30), _d(2027, 1, 2), 5, false),
      ('Jan 1 passing, first year', _d(2026, 1, 1), _d(2026, 12, 30), 1, false),
      ('leap day in a common year', _d(2024, 2, 29), _d(2026, 2, 28), 2, true),
      ('leap day, 3 days later', _d(2024, 2, 29), _d(2026, 3, 3), 2, false),
      ('leap day, 4 days later', _d(2024, 2, 29), _d(2026, 3, 4), null, false),
      ('leap day in a leap year', _d(2024, 2, 29), _d(2028, 2, 29), 4, true),
      (
        '28 Feb in a leap year is before',
        _d(2024, 2, 29),
        _d(2028, 2, 28),
        4,
        false,
      ),
      ('a date in the future', _d(2030, 6, 10), _d(2026, 6, 10), null, false),
    ];
    for (final (name, passed, today, years, isToday) in cases) {
      test(name, () {
        expect(
          anniversaryOn(passed, today),
          years == null ? null : (years: years, isToday: isToday),
        );
      });
    }

    test('uses the calendar day of the local clock, at any hour', () {
      for (final now in [
        DateTime(2026, 6, 10, 0, 0, 1),
        DateTime(2026, 6, 10, 23, 59, 59),
      ]) {
        expect(anniversaryOn(_d(2021, 6, 10), now), (years: 5, isToday: true));
      }
    });
  });

  group('dates', () {
    test('parse and format by parts, never shifted', () {
      for (final text in ['2021-01-01', '2021-12-31', '1934-03-02']) {
        expect(formatDateOnly(parseDateOnly(text)), text);
      }
      // A moment just before or after local midnight keeps its own day.
      expect(
        formatDateOnly(dateOnly(DateTime(2026, 3, 1, 0, 1))),
        '2026-03-01',
      );
      expect(
        formatDateOnly(dateOnly(DateTime(2026, 3, 1, 23, 59))),
        '2026-03-01',
      );
    });

    test('hostile and impossible text is no date', () {
      for (final text in [
        null,
        '',
        'tomorrow',
        '2021-02-30',
        '2021-13-01',
        '2021-1-1',
        '2021-01-01T00:00:00Z',
        "2021-01-01'; drop table persons; --",
        '9' * 5000,
      ]) {
        expect(parseDateOnly(text), isNull, reason: '$text');
      }
    });
  });

  group('who is remembered', () {
    Person person({DateTime? date, String? approx}) => Person(
      id: 'p',
      spaceId: 's',
      fullName: 'P',
      createdBy: 'u',
      deathDate: date,
      approxDeathDate: approx,
    );

    test('an exact or approximate date of passing', () {
      expect(isRemembered(person()), isFalse);
      expect(isRemembered(person(approx: '  ')), isFalse);
      expect(isRemembered(person(approx: 'about 2019')), isTrue);
      expect(isRemembered(person(date: _d(2019, 1, 1))), isTrue);
    });
  });

  group('the feed cards', () {
    test('need the window and a voice this member can hear', () {
      final stories = [
        story('about', narrators: ['mama'], people: ['giddu']),
      ];

      expect(feedAnniversaries([giddu], const [], _d(2026, 12, 24)), isEmpty);
      // Stories about them are not their voice.
      expect(feedAnniversaries([giddu], stories, _d(2026, 12, 24)), isEmpty);
      final cards = feedAnniversaries(
        [giddu],
        [...stories, story('own')],
        _d(2026, 12, 24),
      );
      expect(cards.single.anniversary, (years: 5, isToday: true));
      expect(cards.single.voice.map((s) => s.id), ['own']);
      expect(
        feedAnniversaries([giddu], [story('own')], _d(2026, 11, 1)),
        isEmpty,
      );
    });

    test('an approximate date never shows one', () {
      const person = Person(
        id: 'giddu',
        spaceId: 'sp',
        fullName: 'G',
        createdBy: 'u',
        approxDeathDate: '2021',
      );

      expect(
        feedAnniversaries([person], [story('own')], _d(2026, 12, 24)),
        isEmpty,
      );
    });

    test('voice and memories split the stories', () {
      final all = [
        story('own', people: ['giddu']),
        story('about', narrators: ['mama'], people: ['giddu']),
        story('other', narrators: ['mama']),
      ];

      expect(voiceOf('giddu', all).map((s) => s.id), ['own']);
      expect(memoriesOf('giddu', all).map((s) => s.id), ['about']);
    });
  });
}
