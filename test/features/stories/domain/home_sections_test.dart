import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/domain/home_sections.dart';
import 'package:flutter_test/flutter_test.dart';

Story _story(String id, DateTime at, List<String> narrators) => Story(
  id: id,
  spaceId: 'sp',
  title: id,
  visibility: StoryVisibility.family,
  audioPath: 'a/$id.wav',
  durationSeconds: 60,
  createdBy: 'me',
  createdAt: at,
  narratorIds: narrators,
);

void main() {
  final visit = DateTime(2026, 12, 5, 12);
  final stories = [
    _story('old', DateTime(2026, 12), ['amina']),
    _story('new1', DateTime(2026, 12, 6, 9), ['fatma']),
    _story('new2', DateTime(2026, 12, 6, 10), ['amina', 'ali']),
    _story('mid', DateTime(2026, 12, 3), ['ali']),
  ];

  test('splits around the last visit, newest first', () {
    final s = HomeSections.build(stories: stories, lastVisit: visit);
    expect(s.newStories.map((e) => e.id), ['new2', 'new1']);
    expect(s.earlier.map((e) => e.id), ['mid', 'old']);
    expect(s.newStoryIds, {'new1', 'new2'});
  });

  test('a first visit has nothing new', () {
    final s = HomeSections.build(stories: stories, lastVisit: null);
    expect(s.newStories, isEmpty);
    expect(s.earlier, hasLength(4));
    expect(s.narratorsWithNew, isEmpty);
  });

  test('a story created exactly at the last visit is not new', () {
    final s = HomeSections.build(
      stories: [
        _story('x', visit, ['amina']),
      ],
      lastVisit: visit,
    );
    expect(s.newStories, isEmpty);
  });

  test('rail: every narrator, latest story first, with rings', () {
    final s = HomeSections.build(stories: stories, lastVisit: visit);
    expect(s.railNarratorIds, ['amina', 'ali', 'fatma']);
    expect(s.narratorsWithNew, {'amina', 'ali', 'fatma'});
  });

  test('filtering keeps the rail whole', () {
    final s = HomeSections.build(
      stories: stories,
      lastVisit: visit,
      narratorId: 'fatma',
    );
    expect(s.newStories.map((e) => e.id), ['new1']);
    expect(s.earlier, isEmpty);
    expect(s.railNarratorIds, ['amina', 'ali', 'fatma']);
    expect(s.newStoryIds, hasLength(2));
  });

  test('a narrator with only old stories has no ring', () {
    final s = HomeSections.build(
      stories: [
        _story('a', DateTime(2026, 12, 6), ['n1']),
        _story('b', DateTime(2026), ['n2']),
      ],
      lastVisit: visit,
    );
    expect(s.narratorsWithNew, {'n1'});
  });
}
