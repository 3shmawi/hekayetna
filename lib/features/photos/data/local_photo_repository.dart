import 'dart:async';

import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/sync/sync_engine.dart';
import 'package:family_stories/features/photos/data/models.dart';
import 'package:family_stories/features/photos/data/photo_repository.dart';
import 'package:family_stories/features/stories/data/local_story_repository.dart';

/// Photo details from the on-device database (spec 12). Adding a photo
/// uploads a file, so it needs the internet.
class LocalPhotoRepository implements PhotoRepository {
  LocalPhotoRepository({required this.engine, required this.remote});

  final SyncEngine engine;
  final PhotoRepository remote;

  @override
  Future<Result<List<Photo>>> listPhotos(String spaceId, {String? personId}) =>
      localGuard(engine, () async {
        final rows = await engine.store.rows(RowKind.photo, spaceId: spaceId);
        return [
          for (final r in rows)
            if (Photo.fromJson(r) case final p
                when personId == null || p.personIds.contains(personId))
              p,
        ];
      });

  @override
  Future<Result<Photo>> createPhoto(Photo photo) async {
    final result = await remote.createPhoto(photo);
    if (result case Success(:final value)) {
      await engine.store.putSaved(
        RowKind.photo,
        value.id,
        value.spaceId,
        value.toRow(),
      );
      unawaited(engine.sync());
    }
    return result;
  }

  /// Online only: it changes what others see.
  @override
  Future<Result<void>> deletePhoto(Photo photo) async {
    final result = await remote.deletePhoto(photo);
    if (result is Success<void>) {
      await engine.store.deleteRow(RowKind.photo, photo.id);
      engine.store.announce({RowKind.photo});
      await engine.sync();
    }
    return result;
  }

  @override
  Future<Result<String>> uploadImage(String localPath, String storagePath) =>
      remote.uploadImage(localPath, storagePath);

  @override
  Future<Result<void>> deleteImage(String storagePath) =>
      remote.deleteImage(storagePath);

  @override
  Future<Result<String>> createImageUrl(String imagePath) =>
      remote.createImageUrl(imagePath);
}
