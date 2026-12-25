import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:flutter/foundation.dart';

@immutable
class StoryFilter {
  const StoryFilter({
    this.narratorId,
    this.topic,
    this.personId,
    this.yearFrom,
    this.yearTo,
  });
  final String? narratorId;
  final String? topic;
  final String? personId;
  final int? yearFrom;
  final int? yearTo;

  /// Same rules as the backend query: a story without a year never matches
  /// a year range.
  bool matches(Story s) =>
      (narratorId == null || s.narratorIds.contains(narratorId)) &&
      (topic == null || s.topic == topic) &&
      (personId == null || s.peopleIds.contains(personId)) &&
      (yearFrom == null || (s.approxYear ?? -1) >= yearFrom!) &&
      (yearTo == null || (s.approxYear ?? 1 << 30) <= yearTo!);

  @override
  bool operator ==(Object other) =>
      other is StoryFilter &&
      other.narratorId == narratorId &&
      other.topic == topic &&
      other.personId == personId &&
      other.yearFrom == yearFrom &&
      other.yearTo == yearTo;

  @override
  int get hashCode =>
      Object.hash(narratorId, topic, personId, yearFrom, yearTo);
}

abstract class StoryRepository {
  /// Only stories the signed-in member is authorized to access. Server-side
  /// RLS is the enforcement; the client never filters on the user's behalf.
  Future<Result<List<Story>>> listStories(
    String spaceId, {
    StoryFilter? filter,
  });
  Future<Result<Story?>> getStory(String storyId);
  Future<Result<Story>> createStory(Story story);
  Future<Result<Story>> updateStory(Story story);
  Future<Result<void>> deleteStory(String storyId);
  Future<Result<String>> createAudioUrl(
    String audioPath,
  ); // short-lived signed URL

  /// Uploads a recorded file to the story-audio bucket at [storagePath]
  /// (`<space>/<uploader>/<story>/<file>.m4a`). Upload happens before the story row
  /// exists; the storage insert policy requires only space membership while
  /// reads require story access. Returns the storage path to persist.
  Future<Result<String>> uploadAudio(String localPath, String storagePath);

  /// Size in bytes of the stored audio object, or null when none exists.
  /// Used to verify an object an earlier attempt left before reusing it.
  Future<Result<int?>> audioSize(String storagePath);

  /// Removes an uploaded object. Used when the story-row insert fails after a
  /// successful upload, so no orphan objects accumulate. Only the object's
  /// owner can delete, per the storage delete policy.
  Future<Result<void>> deleteAudio(String storagePath);
}
