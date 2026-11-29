import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';

/// DEMO MODE ONLY. In-memory stories with realistic sample content. Demo data
/// is visibly labeled in the UI and never presented as backend data.
class DemoStoryRepository implements StoryRepository {
  DemoStoryRepository() {
    _stories.add(
      Story(
        id: 's-om-ali',
        spaceId: 'demo-space',
        title: 'The first Om Ali (sample)',
        description: 'How Sitto learned to make Om Ali from her mother.',
        topic: 'ramadan_eid_traditions',
        approxDateLabel: 'Ramadan, late 1950s',
        approxYear: 1958,
        visibility: StoryVisibility.family,
        audioPath: 'demo/om-ali.m4a',
        durationSeconds: 154,
        createdBy: 'demo-user',
        createdAt: DateTime(2026, 11, 20),
        narratorIds: const ['p-sitto'],
        peopleIds: const ['p-sitto', 'p-giddu'],
        // One accessible family photo (renders) and one private photo owned by
        // someone else (locked frame): the grid shows both states honestly.
        photoIds: const ['photo-sample-1', 'photo-sample-3'],
        waveform: _sampleWaveform,
      ),
    );
  }

  /// A fixed 64-bar shape so the demo player looks like a real recording.
  static const _sampleWaveform = <int>[
    30, 55, 70, 40, 85, 60, 95, 50, 75, 35, 65, 90, 45, 70, 55, 80, //
    40, 60, 30, 75, 50, 85, 45, 65, 35, 55, 70, 40, 62, 48, 88, 52, //
    36, 72, 58, 92, 44, 66, 28, 78, 54, 82, 46, 68, 38, 58, 74, 42, //
    64, 50, 86, 56, 34, 76, 60, 90, 48, 70, 32, 62, 52, 80, 44, 66, //
  ];

  final List<Story> _stories = [];
  var _seq = 0;

  @override
  Future<Result<List<Story>>> listStories(
    String spaceId, {
    StoryFilter? filter,
  }) => guard(() => _listStories(spaceId, filter: filter));

  @override
  Future<Result<Story?>> getStory(String storyId) =>
      guard(() => _getStory(storyId));

  @override
  Future<Result<Story>> createStory(Story story) =>
      guard(() => _createStory(story));

  @override
  Future<Result<Story>> updateStory(Story story) =>
      guard(() => _updateStory(story));

  @override
  Future<Result<void>> deleteStory(String storyId) =>
      guard(() => _deleteStory(storyId));

  @override
  Future<Result<String>> createAudioUrl(String audioPath) =>
      guard(() => _createAudioUrl(audioPath));

  @override
  Future<Result<String>> uploadAudio(String localPath, String storagePath) =>
      guard(() => _uploadAudio(localPath, storagePath));

  @override
  Future<Result<int?>> audioSize(String storagePath) async =>
      const Success(null);

  @override
  Future<Result<void>> deleteAudio(String storagePath) =>
      guard(() => _deleteAudio(storagePath));

  Future<List<Story>> _listStories(
    String spaceId, {
    StoryFilter? filter,
  }) async {
    var all = List<Story>.from(_stories);
    final f = filter;
    if (f?.narratorId != null) {
      all = all.where((s) => s.narratorIds.contains(f!.narratorId)).toList();
    }
    if (f?.topic != null) all = all.where((s) => s.topic == f!.topic).toList();
    if (f?.personId != null) {
      all = all.where((s) => s.peopleIds.contains(f!.personId)).toList();
    }
    if (f?.yearFrom != null) {
      all = all.where((s) => (s.approxYear ?? 0) >= f!.yearFrom!).toList();
    }
    if (f?.yearTo != null) {
      all = all.where((s) => (s.approxYear ?? 9999) <= f!.yearTo!).toList();
    }
    all.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return all;
  }

  Future<Story?> _getStory(String storyId) async {
    for (final s in _stories) {
      if (s.id == storyId) return s;
    }
    return null;
  }

  Future<Story> _createStory(Story story) async {
    final s = Story(
      id: 's-${_seq++}',
      spaceId: story.spaceId,
      title: story.title,
      description: story.description,
      topic: story.topic,
      approxDateLabel: story.approxDateLabel,
      approxYear: story.approxYear,
      visibility: story.visibility, // default is always private, set by caller
      audioPath: story.audioPath,
      durationSeconds: story.durationSeconds,
      createdBy: story.createdBy,
      createdAt: DateTime.now(),
      narratorIds: story.narratorIds,
      peopleIds: story.peopleIds,
      photoIds: story.photoIds,
      recipientUserIds: story.recipientUserIds,
    );
    _stories.add(s);
    return s;
  }

  Future<Story> _updateStory(Story story) async {
    final i = _stories.indexWhere((s) => s.id == story.id);
    if (i < 0) throw const NotFoundFailure();
    _stories[i] = story;
    return story;
  }

  Future<void> _deleteStory(String storyId) async {
    _stories.removeWhere((s) => s.id == storyId);
  }

  Future<String> _createAudioUrl(String audioPath) async =>
      'demo://audio/$audioPath';

  Future<String> _uploadAudio(String localPath, String storagePath) async =>
      storagePath;

  Future<void> _deleteAudio(String storagePath) async {}
}
