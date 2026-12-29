import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// "Now" of the Home tests: Sunday 6 Dec 2026, noon.
final DateTime homeNow = DateTime(2026, 12, 6, 12);

/// The last visit: Saturday 5 Dec 2026, 08:00.
final DateTime homeLastVisit = DateTime(2026, 12, 5, 8);

const homeNames = {
  'fatma': 'Sitto Fatma',
  'ali': 'Giddu Ali',
  'mama': 'Mama',
  'hassan': 'Uncle Hassan',
  'nour': 'Nour',
};

Story homeStory(
  String id, {
  required DateTime at,
  String? title,
  List<String> narrators = const ['fatma'],
  List<String> people = const [],
  String? topic = 'ramadan_eid_traditions',
  String createdBy = 'me',
  int seconds = 724,
}) => Story(
  id: id,
  spaceId: 'sp',
  title: title ?? 'Story $id',
  visibility: StoryVisibility.private,
  audioPath: 'a/$id.wav',
  durationSeconds: seconds,
  createdBy: createdBy,
  createdAt: at,
  topic: topic,
  narratorIds: narrators,
  peopleIds: people,
);

/// Three new stories (after the last visit) and two earlier ones.
List<Story> homeStories() => [
  homeStory(
    'n1',
    at: DateTime(2026, 12, 6, 9),
    title: 'The first Om Ali',
    people: ['ali', 'mama'],
  ),
  homeStory(
    'n2',
    at: DateTime(2026, 12, 5, 20),
    title: 'How Giddu met Sitto',
    narrators: ['ali'],
    topic: null,
  ),
  homeStory(
    'n3',
    at: DateTime(2026, 12, 5, 10),
    title: 'Ramadan nights',
    narrators: ['mama'],
  ),
  homeStory(
    'e1',
    at: DateTime(2026, 11, 12),
    title: 'The year we moved',
    narrators: ['hassan'],
    createdBy: 'other',
  ),
  homeStory(
    'e2',
    at: DateTime(2026, 11, 8),
    title: 'Advice for the grandchildren',
  ),
];

HomeView homeView({
  AsyncValue<List<Story>>? stories,
  DateTime? lastVisit,
  bool firstVisit = false,
  String? selected,
  bool solo = false,
  PlayerState player = const PlayerState(),
  Widget? questionSlot,
  Widget? anniversarySlot,
  ValueChanged<String?>? onPerson,
  VoidCallback? onRetry,
  VoidCallback? onSeeQuestions,
  VoidCallback? onSearch,
  void Function(Story, Object)? onMenuAction,
  ValueChanged<String>? onPreviewOpened,
  ValueChanged<bool>? onPlayingCardVisible,
  ValueChanged<Story>? onOpen,
  ValueChanged<Story>? onPlay,
  Map<String, String> names = homeNames,
  Set<String> waitingIds = const {},
}) => HomeView(
  stories: stories ?? AsyncData(homeStories()),
  now: homeNow,
  lastVisit: firstVisit ? null : (lastVisit ?? homeLastVisit),
  selectedNarratorId: selected,
  personNames: names,
  familyName: 'The Ashmawy family',
  isSoloFamily: solo,
  currentUserId: 'me',
  player: player,
  questionSlot: questionSlot,
  anniversarySlot: anniversarySlot,
  onInvite: () {},
  onSearch: onSearch ?? () {},
  onPerson: onPerson ?? (_) {},
  onPlay: onPlay ?? (_) {},
  onOpen: onOpen ?? (_) {},
  onMenuAction: onMenuAction ?? (_, _) {},
  onRefresh: () async {},
  onRetry: onRetry,
  onSeeQuestions: onSeeQuestions ?? () {},
  onPreviewOpened: onPreviewOpened,
  onPlayingCardVisible: onPlayingCardVisible,
  waitingIds: waitingIds,
);
