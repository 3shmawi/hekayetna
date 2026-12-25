import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/memories/domain/memory.dart';
import 'package:family_stories/features/memories/domain/memory_feedback.dart';
import 'package:family_stories/features/memories/domain/memory_link.dart';
import 'package:family_stories/features/memories/domain/memory_picker.dart';
import 'package:family_stories/features/prompts/domain/interview_prompt.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// A Monday.
final _monday = DateTime(2026, 12, 21, 12);

Person _person(String id, {DateTime? birth, DateTime? death, String? about}) =>
    Person(
      id: id,
      spaceId: 'sp',
      fullName: id,
      createdBy: 'u1',
      birthDate: birth,
      deathDate: death,
      approxDeathDate: about,
    );

Story _story(
  String id, {
  DateTime? at,
  List<String> narrators = const [],
  List<String> people = const [],
  int? year,
  String by = 'u2',
  StoryVisibility visibility = StoryVisibility.family,
}) => Story(
  id: id,
  spaceId: 'sp',
  title: id,
  visibility: visibility,
  audioPath: 'a/$id',
  durationSeconds: 60,
  createdBy: by,
  createdAt: at ?? DateTime(2026, 12, 20),
  narratorIds: narrators,
  peopleIds: people,
  approxYear: year,
);

final _question = WeekQuestion(
  prompt: const InterviewPrompt(
    id: 'childhood_street',
    topic: 'childhood_first_home',
    audience: PromptAudience.any,
    en: PromptText(question: 'Which street?', followUps: []),
    ar: PromptText(question: 'أنهي شارع؟', followUps: []),
  ),
  person: _person('asked'),
);

/// A story id whose own day in 2026 is 21 December.
final String _oldTimes = Iterable.generate(
  20000,
  (i) => 'old$i',
).firstWhere((id) => aboutThisTimeDay(id, 2026) == DateTime.utc(2026, 12, 21));

List<String> _keys(List<Memory> memories) => [for (final m in memories) m.key];

void main() {
  test('every kind, in the order of the table', () {
    // Arrange: Monday 21 December 2026.
    final persons = [
      _person('gone', death: DateTime.utc(2020, 12, 22)),
      _person('born', birth: DateTime.utc(1950, 12, 23)),
    ];
    final stories = [
      _story('voice', narrators: ['gone']),
      _story('year-ago', at: DateTime(2025, 12, 21)),
      _story(_oldTimes, year: 2001),
    ];

    // Act
    final picked = pickMemories(
      today: _monday,
      stories: stories,
      persons: persons,
      question: _question,
    );

    // Assert
    expect(_keys(picked), [
      'anniversary:gone',
      'birthday:born',
      'on_this_day:year-ago',
      'told_about_this_time:$_oldTimes',
      'question:childhood_street',
    ]);
    expect(picked.first.story?.id, 'voice');
    expect(picked.first.isDay, isFalse);
    expect(picked.first.years, 6);
    expect(picked[2].years, 1);
    expect(picked[3].years, 25);
  });

  test('never more than five', () {
    final stories = [
      for (var i = 1; i <= 8; i++)
        _story('s$i', at: DateTime(2026 - i, 12, 21)),
    ];

    final picked = pickMemories(
      today: _monday,
      stories: stories,
      persons: const [],
    );

    expect(_keys(picked), [for (var i = 1; i <= 5; i++) 'on_this_day:s$i']);
  });

  test('never two about the same story', () {
    final picked = pickMemories(
      today: _monday,
      stories: [
        _story(
          's',
          at: DateTime(2025, 12, 21),
          narrators: ['gone'],
          year: 2001,
        ),
      ],
      persons: [_person('gone', death: DateTime.utc(2020, 12, 21))],
    );

    expect(_keys(picked), ['anniversary:gone']);
  });

  test('an anniversary needs a story the member can hear', () {
    final persons = [_person('gone', death: DateTime.utc(2020, 12, 21))];

    expect(
      pickMemories(today: _monday, stories: const [], persons: persons),
      isEmpty,
    );
    expect(
      pickMemories(
        today: _monday,
        stories: [
          _story('about', people: ['gone']),
        ],
        persons: persons,
      ).single.story?.id,
      'about',
    );
  });

  group('birthdays', () {
    test('today and the next two days, not the third or yesterday', () {
      final persons = [
        for (final d in [20, 21, 23, 24])
          _person('d$d', birth: DateTime.utc(1950, 12, d)),
      ];

      final picked = pickMemories(
        today: _monday,
        stories: const [],
        persons: persons,
      );

      expect(_keys(picked), ['birthday:d21', 'birthday:d23']);
      expect(picked.first.isDay, isTrue);
      expect(picked.last.isDay, isFalse);
    });

    test('the living are nudged, the passed are heard, never asked', () {
      final birth = DateTime.utc(1950, 12, 21);
      final persons = [
        _person('living', birth: birth),
        _person('approx', birth: birth, about: 'about 2019'),
        _person('quiet', birth: birth, about: '2019'),
      ];

      final picked = pickMemories(
        today: _monday,
        stories: [
          _story('hers', narrators: ['approx']),
        ],
        persons: persons,
      );

      // `quiet` passed and there is nothing to hear: nothing to say.
      expect(_keys(picked), ['birthday:approx', 'birthday:living']);
      expect(picked.first.passed, isTrue);
      expect(picked.first.story?.id, 'hers');
      expect(picked.last.passed, isFalse);
      expect(picked.last.story, isNull);
    });

    test('nobody is asked about their own childhood', () {
      final picked = pickMemories(
        today: _monday,
        stories: const [],
        persons: [_person('me', birth: DateTime.utc(1990, 12, 21))],
        myPersonId: 'me',
      );

      expect(picked, isEmpty);
    });

    test('29 February is 28 February in common years', () {
      final birth = DateTime.utc(2000, 2, 29);

      expect(daysToBirthday(birth, DateTime(2027, 2, 28)), 0);
      expect(daysToBirthday(birth, DateTime(2028, 2, 28)), 1);
      expect(daysToBirthday(birth, DateTime(2028, 2, 29)), 0);
      expect(daysToBirthday(birth, DateTime(2026, 12, 31)), 59);
    });

    test('crosses the new year', () {
      expect(daysToBirthday(DateTime.utc(1950), DateTime(2026, 12, 31)), 1);
    });
  });

  test('on this day covers leap day stories in common years', () {
    final stories = [_story('leap', at: DateTime(2024, 2, 29, 12))];

    final common = pickMemories(
      today: DateTime(2027, 2, 28),
      stories: stories,
      persons: const [],
    );
    final leap = pickMemories(
      today: DateTime(2028, 2, 28),
      stories: stories,
      persons: const [],
    );

    expect(_keys(common), ['on_this_day:leap']);
    expect(leap, isEmpty);
  });

  group('told about this time', () {
    test('only exactly 25, 50, 75 years, on its own day once a year', () {
      final stories = [
        _story('round', at: DateTime(2023, 3, 5), year: 1976),
        _story('odd', at: DateTime(2023, 3, 5), year: 1977),
      ];
      var days = <String>[];

      for (var i = 0; i < 365; i++) {
        final day = DateTime(2026, 1, 1 + i);
        days = [
          ...days,
          for (final m in pickMemories(
            today: day,
            stories: stories,
            persons: const [],
          ))
            if (m.kind == MemoryKind.toldAboutThisTime)
              '${m.id} ${day.month}-${day.day}',
        ];
      }

      final own = aboutThisTimeDay('round', 2026);
      expect(days, ['round ${own.month}-${own.day}']);
    });
  });

  group('not heard', () {
    final old = [
      _story('older', at: DateTime(2026, 10)),
      _story('newer', at: DateTime(2026, 11)),
      _story('new', at: DateTime(2026, 12, 10)),
      _story('mine', at: DateTime(2026, 11, 2), by: 'u1'),
      _story(
        'private',
        at: DateTime(2026, 11, 3),
        visibility: StoryVisibility.private,
      ),
    ];

    List<String> week(DateTime from, {Set<String>? finished = const {}}) => [
      for (var i = 0; i < 7; i++)
        ..._keys(
          pickMemories(
            today: from.add(Duration(days: i)),
            stories: old,
            persons: const [],
            finished: finished,
            myUserId: 'u1',
          ),
        ),
    ];

    test('once a week, the newest one older than 30 days', () {
      expect(week(_monday), ['not_heard:newer']);
      expect(week(_monday.add(const Duration(days: 7))), ['not_heard:newer']);
    });

    test('a finished story is not offered', () {
      expect(week(_monday, finished: {'newer'}), ['not_heard:older']);
    });

    test('nothing without a listening history', () {
      expect(week(_monday, finished: null), isEmpty);
    });
  });

  test('the question shows on Monday only', () {
    List<Memory> on(int day) => pickMemories(
      today: DateTime(2026, 12, day),
      stories: const [],
      persons: const [],
      question: _question,
    );

    expect(on(21), hasLength(1));
    expect(on(22), isEmpty);
  });

  test('a hidden memory never comes back', () {
    final picked = pickMemories(
      today: _monday,
      stories: [_story('s', at: DateTime(2025, 12, 21))],
      persons: const [],
      feedback: const MemoryFeedback(hidden: {'on_this_day:s'}),
    );

    expect(picked, isEmpty);
  });

  test('"fewer like this" halves the kind for 90 days', () {
    final chosen = DateTime.utc(2026, 12);
    final feedback = MemoryFeedback(fewer: {MemoryKind.birthday: chosen});
    final persons = [
      // A birthday on every day is made by one person per tested day.
      for (var i = 0; i < 200; i++)
        _person('p$i', birth: DateTime.utc(1950, 12, 1 + i)),
    ];
    int shownBetween(int first, int last) {
      var shown = 0;
      for (var i = first; i < last; i++) {
        shown += pickMemories(
          today: DateTime(2026, 12, 1 + i),
          stories: const [],
          persons: [persons[i]],
          feedback: feedback,
        ).length;
      }
      return shown;
    }

    expect(shownBetween(0, 90), inInclusiveRange(30, 60));
    expect(shownBetween(90, 120), 30);
  });

  group('links and payloads are parsed strictly', () {
    test('a good one', () {
      expect(parseMemoryPayload('not_heard/s-1'), (
        kind: MemoryKind.notHeard,
        id: 's-1',
      ));
    });

    test('anything else is nothing', () {
      for (final bad in [
        null,
        '',
        'not_heard',
        'not_heard/',
        'nope/s1',
        'not_heard/s1/extra',
        'not_heard/../account',
        'not_heard/s1?x=1',
        'not_heard/<script>',
        'not_heard/${'a' * 65}',
        "question/x'; drop table--",
      ]) {
        expect(parseMemoryPayload(bad), isNull, reason: bad);
      }
    });
  });
}
