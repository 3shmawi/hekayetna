import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/stories/data/story_search.dart';
import 'package:family_stories/features/transcripts/data/models.dart';
import 'package:family_stories/features/transcripts/data/transcript_repository.dart';

/// DEMO MODE ONLY: made-up words for the fictional sample story, held in
/// memory. Nothing is sent anywhere.
class DemoTranscriptRepository implements TranscriptRepository {
  static const sampleStoryId = 's-om-ali';

  static const sampleSegments = [
    TranscriptSegment(
      startMs: 0,
      endMs: 9000,
      text: 'We lived in Shubra then, two streets from the railway.',
    ),
    TranscriptSegment(
      startMs: 9000,
      endMs: 21000,
      text: 'My mother made Om Ali on the first night of Ramadan.',
    ),
    TranscriptSegment(
      startMs: 21000,
      endMs: 34000,
      text: 'She never measured the milk. She listened to it.',
    ),
    TranscriptSegment(
      startMs: 34000,
      endMs: 47000,
      text: 'كانت بتقول: اللبن لما يضحك يبقى خلاص.',
    ),
    TranscriptSegment(
      startMs: 47000,
      endMs: 60000,
      text: 'I still wait for it to laugh before I pour it.',
    ),
  ];

  var _enabled = true;
  var _deleted = false;
  final _optedOut = <String>{};

  bool _has(String storyId) =>
      !_deleted && storyId == sampleStoryId && !_optedOut.contains(storyId);

  @override
  Future<Result<StoryWords?>> words(String storyId) async => Success(
    StoryWords(
      status: _has(storyId) ? TranscriptStatus.ready : null,
      segments: _has(storyId) ? sampleSegments : const [],
      familyEnabled: _enabled,
      isCreator: true,
      optedOut: _optedOut.contains(storyId),
    ),
  );

  @override
  Future<Result<TranscriptionSettings?>> settings(String spaceId) async =>
      Success(
        TranscriptionSettings(
          available: true,
          providerName: 'Sample service (demo)',
          enabled: _enabled,
          isOwner: true,
          hasWords: !_deleted,
        ),
      );

  @override
  Future<Result<void>> setEnabled(
    String spaceId, {
    required bool enabled,
  }) async {
    _enabled = enabled;
    return const Success(null);
  }

  @override
  Future<Result<void>> deleteAll(String spaceId) async {
    _deleted = true;
    return const Success(null);
  }

  @override
  Future<Result<void>> setOptOut(String storyId, {required bool optOut}) async {
    optOut ? _optedOut.add(storyId) : _optedOut.remove(storyId);
    return const Success(null);
  }

  @override
  Future<Result<bool>> request(String storyId) async => const Success(false);

  @override
  Future<Result<List<WordsHit>>> search(String query, String spaceId) async {
    final needle = normalizeForSearch(query);
    if (needle.isEmpty || !_has(sampleStoryId)) return const Success([]);
    for (final s in sampleSegments) {
      if (normalizeForSearch(s.text).contains(needle)) {
        return Success([
          WordsHit(storyId: sampleStoryId, startMs: s.startMs, snippet: s.text),
        ]);
      }
    }
    return const Success([]);
  }
}
