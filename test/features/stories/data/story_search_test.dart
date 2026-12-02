import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_search.dart';
import 'package:flutter_test/flutter_test.dart';

Story _s(
  String id,
  String title, {
  String? description,
  String? topic,
  List<String> narrators = const [],
  List<String> people = const [],
  int day = 1,
}) => Story(
  id: id,
  spaceId: 's',
  title: title,
  description: description,
  topic: topic,
  visibility: StoryVisibility.family,
  audioPath: 'a/$id',
  durationSeconds: 60,
  createdBy: 'u',
  createdAt: DateTime(2026, 1, day),
  narratorIds: narrators,
  peopleIds: people,
);

const _names = {'sitto': 'Sitto Amina', 'asma': 'أسماء', 'giddu': 'Giddu'};

String _label(String topic) =>
    topic == 'ramadan_eid_traditions' ? 'Ramadan & Eid' : topic;

List<String> _ids(List<Story> l) => [for (final s in l) s.id];

void main() {
  final stories = [
    _s('1', 'The first Om Ali', narrators: ['sitto']),
    _s('2', 'Wedding day', topic: 'ramadan_eid_traditions', day: 2),
    _s('3', 'Old house', description: 'Where Om Ali was cooked', day: 3),
    _s('4', 'Songs', narrators: ['asma'], people: ['giddu'], day: 4),
  ];

  List<String> find(String q, {List<Story>? from}) => _ids(
    searchStories(from ?? stories, q, names: _names, topicLabel: _label),
  );

  group('matching', () {
    test('title, case-insensitive and trimmed', () {
      expect(find('  WEDDING '), ['2']);
    });

    test('description', () {
      expect(find('cooked'), ['3']);
    });

    test('narrator and people names', () {
      expect(find('amina'), ['1']);
      expect(find('giddu'), ['4']);
    });

    test('localized topic label', () {
      expect(find('eid'), ['2']);
    });

    test('a story without names or topic still works', () {
      expect(find('house', from: [_s('x', 'House')]), ['x']);
      expect(searchStories([_s('x', 'House')], 'sitto'), isEmpty);
    });
  });

  group('Arabic', () {
    test('اسماء finds أسماء, in both directions', () {
      expect(find('اسماء'), ['4']);
      expect(find('أسماء'), ['4']);
      expect(find('إسماء'), ['4']);
    });

    test('tashkeel and tatweel are ignored', () {
      final arabic = [_s('a', 'حكاية جدّتي'), _s('b', 'مدرسة')];
      expect(find('جدتي', from: arabic), ['a']);
      expect(find('جـــدتي', from: arabic), ['a']);
      expect(find('جَدَّتي', from: arabic), ['a']);
    });

    test('ى = ي and ة = ه', () {
      final arabic = [_s('a', 'مدرسه موسى')];
      expect(find('مدرسة', from: arabic), ['a']);
      expect(find('موسي', from: arabic), ['a']);
    });

    test('normalizeForSearch folds the letters', () {
      expect(normalizeForSearch('  أُمّ  ـ إبراهيم '), 'ام ابراهيم');
    });
  });

  group('ranking', () {
    test('title matches first, then the rest, newest first in each', () {
      final list = [
        _s('old-title', 'Om Ali'),
        _s('new-desc', 'Pie', description: 'om ali recipe', day: 9),
        _s('new-title', 'More Om Ali', day: 5),
        _s('old-desc', 'Tea', description: 'about om ali', day: 2),
      ];
      expect(find('om ali', from: list), [
        'new-title',
        'old-title',
        'new-desc',
        'old-desc',
      ]);
    });

    test('does not change the list it was given', () {
      final copy = [...stories];
      find('om');
      expect(_ids(stories), _ids(copy));
    });
  });

  group('empty and hostile input', () {
    test('empty and whitespace-only queries match nothing', () {
      for (final q in ['', ' ', '   ', '\n\t', '\u200F', '\u200E \u202B']) {
        expect(find(q), isEmpty, reason: 'query "$q"');
      }
    });

    test('a 10 000 character query neither throws nor matches', () {
      expect(find('a' * 10000), isEmpty);
      expect(find('om ali ' * 2000), isEmpty);
    });

    test('regex characters are plain text', () {
      for (final q in [
        '.*',
        '[(',
        r'\',
        '(a|b)',
        '^',
        r'$',
        '+',
        '?',
        '{1,}',
      ]) {
        expect(() => find(q), returnsNormally, reason: q);
        expect(find(q), isEmpty, reason: q);
      }
      expect(find('.*', from: [_s('x', 'Why .* works')]), ['x']);
    });

    test('markup, direction marks and emoji are harmless', () {
      for (final q in [
        '<script>alert(1)</script>',
        "'; drop table stories; --",
        '\u202Eevil',
        '😀',
        '👨\u200D👩\u200D👧',
      ]) {
        expect(() => find(q), returnsNormally, reason: q);
        expect(find(q), isEmpty, reason: q);
      }
    });

    test('direction marks inside a real query are ignored', () {
      expect(find('\u200Fwedding\u200E'), ['2']);
    });

    test('an emoji in a title can be found', () {
      expect(find('😀', from: [_s('x', 'Funny 😀')]), ['x']);
    });
  });

  test('the analytics properties never carry the query', () {
    final props = searchEventProperties(resultCount: 3, queryLength: 9);
    expect(props, {'result_count': 3, 'query_length': 9});
  });
}
