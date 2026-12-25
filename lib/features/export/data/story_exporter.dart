import 'dart:async';
import 'dart:io';

import 'package:family_stories/core/media/download_plan.dart';
import 'package:family_stories/core/network/connectivity.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/export/data/audio_fetcher.dart';
import 'package:family_stories/features/export/data/export_cancel.dart';
import 'package:family_stories/features/export/data/export_files.dart';
import 'package:family_stories/features/export/data/export_manifest.dart';
import 'package:family_stories/features/export/data/export_names.dart';
import 'package:family_stories/features/export/data/export_zip.dart';
import 'package:family_stories/features/family/data/family_repository.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:family_stories/l10n/l10n.dart';

/// What an export would hold, shown before it starts.
class ExportPlan {
  const ExportPlan({
    required this.stories,
    this.totalBytes = 0,
    this.missingBytes = 0,
  });

  /// What the member can hear, oldest first.
  final List<Story> stories;

  /// Real sizes of the files on the phone, estimates for the rest.
  final int totalBytes;

  /// The part that has to be downloaded.
  final int missingBytes;

  /// Room needed: the downloads, the ZIP, and the copy the share sheet makes
  /// of it on Android.
  int get requiredBytes => missingBytes + 2 * totalBytes + _margin;

  static const int _margin = 10 * 1000 * 1000;
}

enum ExportFailure { noSpace, offline, fetch, other }

sealed class ExportResult {
  const ExportResult();
}

class ExportSucceeded extends ExportResult {
  const ExportSucceeded({
    required this.path,
    required this.total,
    required this.missing,
  });

  final String path;
  final int total;
  final int missing;
}

class ExportFailed extends ExportResult {
  const ExportFailed(this.reason, {this.neededBytes = 0});

  final ExportFailure reason;
  final int neededBytes;
}

/// Where an export stands: getting the recordings, then [packing] them.
typedef ExportProgress = void Function(int done, int total, {bool packing});

/// Builds the ZIP of "Download our stories". Only what the repository lists
/// for the signed-in member goes in; nothing is sent to the server.
class StoryExporter {
  StoryExporter({
    required this.stories,
    required this.family,
    required this.localPath,
    required this.signUrl,
    required this.connection,
    required this.files,
    required this.fetcher,
    required this.openZip,
    required this.freeBytes,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final StoryRepository stories;
  final FamilyRepository family;

  /// The library's copy of a story, if it has one. Only read.
  final Future<String?> Function(String storyId) localPath;

  /// A fresh signed URL (the existing method; it lives 15 minutes).
  final Future<Result<String>> Function(String audioPath) signUrl;
  final Future<ConnectionKind> Function() connection;
  final ExportFiles files;
  final AudioFetcher fetcher;
  final ZipOpener openZip;
  final Future<int?> Function() freeBytes;
  final DateTime Function() _clock;

  Future<List<Story>> _list(String spaceId) async =>
      [...(await stories.listStories(spaceId)).unwrap()]
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  Future<ExportPlan> plan(String spaceId) async {
    final list = await _list(spaceId);
    var total = 0;
    var missing = 0;
    for (final story in list) {
      final path = await localPath(story.id);
      if (path != null && File(path).existsSync()) {
        total += File(path).lengthSync();
      } else {
        final bytes = estimatedAudioBytes(story.durationSeconds);
        total += bytes;
        missing += bytes;
      }
    }
    return ExportPlan(stories: list, totalBytes: total, missingBytes: missing);
  }

  /// Runs one export. Missing files are downloaded on Wi-Fi, or on mobile
  /// data when [allowMobile]. A story that can't be fetched, or that the
  /// member lost meanwhile, is listed as missing. Throws [ExportCancelled].
  Future<ExportResult> run(
    FamilySpace space, {
    required AppLocalizations l10n,
    required ExportCancel cancel,
    required ExportProgress onProgress,
    bool allowMobile = false,
  }) async {
    void check() {
      if (cancel.isCancelled) throw const ExportCancelled();
    }

    await files.wipe();
    final planned = await plan(space.id);
    check();
    final free = await freeBytes();
    if (free != null && free < planned.requiredBytes) {
      return ExportFailed(
        ExportFailure.noSpace,
        neededBytes: planned.requiredBytes - free,
      );
    }
    final list = planned.stories;
    final job = await files.newJob();
    ZipSession? zip;
    try {
      // 1. Every recording on the phone.
      final downloaded = <String, File>{};
      for (var i = 0; i < list.length; i++) {
        check();
        onProgress(i, list.length);
        final story = list[i];
        if (await localPath(story.id) != null) continue;
        final kind = await connection();
        if (kind == ConnectionKind.none ||
            (kind == ConnectionKind.mobile && !allowMobile)) {
          continue;
        }
        check();
        final url = await signUrl(story.audioPath);
        check();
        if (url case Success(:final value)) {
          final target = File('${job.path}/$i.part');
          if (await fetcher.fetch(value, target, cancel)) {
            downloaded[story.id] = target;
          } else {
            ExportFiles.delete(target);
          }
        }
      }
      check();

      // 2. Asked again: a story removed or no longer shared stays out.
      final now = await stories.listStories(space.id);
      final still = switch (now) {
        Success(:final value) => {for (final s in value) s.id},
        Failed() => {for (final s in list) s.id},
      };
      final manifest = ExportManifest(
        l10n: l10n,
        familyName: space.name,
        exportedAt: _clock(),
        people: (await family.listPersons(space.id)).unwrap(),
        members: (await family.listMembers(space.id)).unwrap(),
      );
      check();

      // 3. The ZIP.
      final part = '${job.path}/archive.zip.part';
      final opened = zip = await openZip(part);
      // A long file being copied stops too.
      unawaited(cancel.cancelled.then((_) => opened.abort()));
      final entries = <(Story, String?)>[];
      var added = 0;
      for (var i = 0; i < list.length; i++) {
        check();
        onProgress(i, list.length, packing: true);
        final story = list[i];
        final file = downloaded[story.id];
        final path = !still.contains(story.id)
            ? null
            : file?.path ?? await localPath(story.id);
        String? name;
        if (path != null) {
          // A download is named `.part`: the stored path says what it is.
          final entry = audioEntryName(
            i + 1,
            story.title,
            audioExtension(file == null ? path : story.audioPath),
          );
          if (await zip.addFile(path, entry)) {
            name = entry;
            added++;
          }
        }
        if (file != null) ExportFiles.delete(file);
        entries.add((story, name));
      }
      check();
      if (added == 0 && list.isNotEmpty) {
        await zip.abort();
        final kind = await connection();
        return ExportFailed(
          kind == ConnectionKind.none
              ? ExportFailure.offline
              : ExportFailure.fetch,
        );
      }
      await zip.addText('stories.json', manifest.json(entries));
      await zip.addText('README.txt', manifest.readme(entries));
      await zip.close();
      check();
      final name = archiveFileName(l10n.appTitle, space.name, _clock());
      final target = File(
        part,
      ).renameSync('${(await files.root()).path}/$name');
      onProgress(list.length, list.length, packing: true);
      return ExportSucceeded(
        path: target.path,
        total: list.length,
        missing: list.length - added,
      );
    } on ZipFailure catch (error) {
      if (cancel.isCancelled) throw const ExportCancelled();
      return ExportFailed(
        error.noSpace ? ExportFailure.noSpace : ExportFailure.other,
      );
    } on FileSystemException catch (error) {
      if (cancel.isCancelled) throw const ExportCancelled();
      return ExportFailed(
        error.osError?.errorCode == 28
            ? ExportFailure.noSpace
            : ExportFailure.other,
      );
    } finally {
      // Also stops the ZIP after a cancel or an error.
      await zip?.abort();
      ExportFiles.delete(job);
    }
  }
}
