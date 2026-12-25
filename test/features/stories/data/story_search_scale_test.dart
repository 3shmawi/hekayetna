import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_search.dart';
import 'package:flutter_test/flutter_test.dart';

Person _person(String id, String name) =>
    Person(id: id, spaceId: 'sp', fullName: name, createdBy: 'me');

void main() {
  group('searchPeople', () {
    final persons = [
      _person('1', 'أسماء علي'),
      _person('2', 'Sitto Fatma'),
      _person('3', 'Ahmed'),
    ];

    test('matches by name with the stories normalisation, by name order', () {
      expect(searchPeople(persons, 'اسماء').single.id, '1');
      expect([for (final p in searchPeople(persons, 'a')) p.id], ['3', '2']);
    });

    test('hostile input matches nothing or plain text only', () {
      for (final q in ['', '   ', '\u200B', '.*', '[(', 'x' * 5000]) {
        expect(searchPeople(persons, q), isEmpty, reason: q);
      }
    });
  });

  test('2,000 stories: each topic is worked out once, not per story', () {
    final stories = [
      for (var i = 0; i < 2000; i++)
        Story(
          id: '$i',
          spaceId: 'sp',
          title: 'Story $i',
          topic: i.isEven ? 'a' : 'b',
          visibility: StoryVisibility.family,
          audioPath: 'a/$i',
          durationSeconds: 1,
          createdBy: 'me',
          createdAt: DateTime(2026).add(Duration(minutes: i)),
          narratorIds: const ['p'],
        ),
    ];
    var labels = 0;

    final found = searchStories(
      stories,
      'zzz',
      names: const {'p': 'Nour'},
      topicLabel: (t) {
        labels++;
        return t;
      },
    );

    expect(found, isEmpty);
    expect(labels, 2);
    expect(
      searchStories(stories, 'nour', names: const {'p': 'Nour'}),
      hasLength(2000),
    );
  });
}
