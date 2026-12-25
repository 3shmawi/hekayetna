import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// What the send queue asks the server. Every call is safe to repeat.
abstract class TransferRemote {
  /// A URL (with its own token, good for two hours) to PUT one object to.
  Future<Result<String>> signedUploadUrl(String storagePath);

  Future<Result<int?>> storedSize(String storagePath);

  Future<Result<void>> deleteObject(String storagePath);

  /// Creates the story, or makes the row an earlier try left match it.
  Future<Result<Story>> saveStory(Story story);
}

class SupabaseTransferRemote implements TransferRemote {
  SupabaseTransferRemote({
    required this.stories,
    required this._client,
    required this.userId,
  });

  /// The server itself, not the phone's copy.
  final StoryRepository stories;
  final SupabaseClient _client;
  final String userId;

  static const bucket = 'story-audio';

  @override
  Future<Result<String>> signedUploadUrl(String storagePath) => guard(
    () async =>
        (await _client.storage.from(bucket).createSignedUploadUrl(storagePath))
            .signedUrl,
    retries: 0,
    timeout: const Duration(seconds: 30),
  );

  @override
  Future<Result<int?>> storedSize(String storagePath) =>
      stories.audioSize(storagePath);

  @override
  Future<Result<void>> deleteObject(String storagePath) =>
      stories.deleteAudio(storagePath);

  @override
  Future<Result<Story>> saveStory(Story story) async {
    switch (await stories.getStory(story.id)) {
      case Failed(:final failure):
        return Failed(failure);
      case Success(value: null):
        return await stories.createStory(story);
      case Success(value: final existing?):
        if (existing.createdBy != userId ||
            existing.spaceId != story.spaceId ||
            existing.audioPath != story.audioPath) {
          return const Failed(ConflictFailure());
        }
        // Edited on this phone since the row was made, or grants that have
        // to be taken back: the latest version wins. Otherwise only what an
        // interrupted create left out is added.
        return await (differs(existing, story)
            ? stories.updateStory(story)
            : stories.createStory(story));
    }
  }

  /// Whether the row has something [wanted] doesn't, or other details.
  @visibleForTesting
  static bool differs(Story stored, Story wanted) =>
      stored.title != wanted.title ||
      stored.description != wanted.description ||
      stored.topic != wanted.topic ||
      stored.approxDateLabel != wanted.approxDateLabel ||
      stored.approxYear != wanted.approxYear ||
      stored.visibility != wanted.visibility ||
      !wanted.narratorIds.toSet().containsAll(stored.narratorIds) ||
      !wanted.peopleIds.toSet().containsAll(stored.peopleIds) ||
      !wanted.photoIds.toSet().containsAll(stored.photoIds) ||
      (wanted.visibility == StoryVisibility.selected &&
          !wanted.recipientUserIds.toSet().containsAll(
            stored.recipientUserIds,
          ));
}
