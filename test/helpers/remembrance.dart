import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/models.dart';

/// A man who passed on 24 December 2021.
final giddu = Person(
  id: 'giddu',
  spaceId: 'sp',
  fullName: 'Giddu Mahmoud',
  createdBy: 'u1',
  gender: PersonGender.male,
  birthDate: DateTime.utc(1934, 3, 2),
  deathDate: DateTime.utc(2021, 12, 24),
);

Person remembered({
  PersonGender? gender = PersonGender.male,
  bool mercy = true,
  String name = 'Giddu Mahmoud',
  String? photoPath,
}) => Person(
  id: 'giddu',
  spaceId: 'sp',
  fullName: name,
  createdBy: 'u1',
  gender: gender,
  photoPath: photoPath,
  birthDate: DateTime.utc(1934, 3, 2),
  deathDate: DateTime.utc(2021, 12, 24),
  showMercyLine: mercy,
);

Story story(
  String id, {
  String? title,
  List<String> narrators = const ['giddu'],
  List<String> people = const [],
}) => Story(
  id: id,
  spaceId: 'sp',
  title: title ?? 'Story $id',
  visibility: StoryVisibility.family,
  audioPath: 'a/$id.m4a',
  durationSeconds: 95,
  createdBy: 'u1',
  createdAt: DateTime(2026),
  narratorIds: narrators,
  peopleIds: people,
);
