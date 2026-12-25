import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/connectivity.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/export/data/audio_fetcher.dart';
import 'package:family_stories/features/export/data/export_cancel.dart';
import 'package:family_stories/features/export/data/export_files.dart';
import 'package:family_stories/features/export/data/export_zip.dart';
import 'package:family_stories/features/export/data/story_exporter.dart';
import 'package:family_stories/features/family/data/demo_family_repository.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/demo_story_repository.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';

const exportSpace = FamilySpace(
  id: 'demo-space',
  name: 'The Ashmawy family',
  inviteCode: 'secret-invite-uuid',
  inviteShortCode: 'ABC2345',
);

/// Random but repeatable content.
Uint8List sampleBytes(int length, [int seed = 1]) {
  final random = Random(seed);
  return Uint8List.fromList(List.generate(length, (_) => random.nextInt(256)));
}

Story exportStory(
  String id, {
  String? title,
  String createdBy = 'demo-user',
  int day = 1,
  int seconds = 60,
}) => Story(
  id: id,
  spaceId: exportSpace.id,
  title: title ?? 'Story $id',
  description: 'About $id',
  topic: 'ramadan_eid_traditions',
  approxDateLabel: 'Summer 1960',
  approxYear: 1960,
  visibility: StoryVisibility.selected,
  audioPath: 'demo-space/$createdBy/$id/secret-object.m4a',
  durationSeconds: seconds,
  createdBy: createdBy,
  createdAt: DateTime.utc(2026, 11, day),
  narratorIds: const ['p-sitto'],
  peopleIds: const ['p-sitto', 'p-giddu', 'p-unknown'],
  recipientUserIds: const ['secret-recipient-id'],
);

/// Only what [visible] holds is listed: what the member can hear.
class ListedStories extends DemoStoryRepository {
  ListedStories(this.visible);

  List<Story> visible;
  int lists = 0;

  /// Runs before each listing.
  void Function(int call)? onList;
  AppFailure? failure;

  @override
  Future<Result<List<Story>>> listStories(
    String spaceId, {
    StoryFilter? filter,
  }) async {
    onList?.call(++lists);
    final error = failure;
    return error == null ? Success([...visible]) : Failed(error);
  }
}

/// The "network": the bytes behind each signed URL.
class FakeFetcher implements AudioFetcher {
  final files = <String, List<int>>{};
  final fetched = <String>[];

  /// Holds every download until completed or cancelled.
  Completer<void>? gate;

  @override
  Future<bool> fetch(String url, File target, ExportCancel cancel) async {
    fetched.add(url);
    final wait = gate;
    if (wait != null) await Future.any([wait.future, cancel.cancelled]);
    if (cancel.isCancelled) return false;
    final bytes = files[url.split('token=').first];
    if (bytes == null) return false;
    target.writeAsBytesSync(bytes);
    return true;
  }
}

/// An exporter over real files in a temporary directory.
class ExportHarness {
  ExportHarness({List<Story>? stories}) {
    repository = ListedStories(
      stories ?? [exportStory('s1'), exportStory('s2', day: 2)],
    );
    temp = Directory.systemTemp.createTempSync('export_test');
    for (final story in repository.visible) {
      fetcher.files[urlOf(story.audioPath)] = sampleBytes(
        3000,
        story.id.hashCode,
      );
    }
    exportFiles = ExportFiles(temporary: () async => temp);
  }

  late final ListedStories repository;
  late final Directory temp;
  late final ExportFiles exportFiles;
  final fetcher = FakeFetcher();
  final local = <String, String>{};
  final signed = <String>[];
  ConnectionKind kind = ConnectionKind.wifi;
  int? free;
  ZipOpener openZip = IsolateZipSession.open;

  static String urlOf(String audioPath) =>
      'https://files.example.com/$audioPath?';

  /// The story is already on the phone, with these bytes.
  String keepLocally(String id, List<int> bytes) {
    final file = File('${temp.path}/library/$id.m4a')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes);
    return local[id] = file.path;
  }

  late final StoryExporter exporter = StoryExporter(
    stories: repository,
    family: DemoFamilyRepository(),
    localPath: (id) async => local[id],
    signUrl: (path) async {
      signed.add(path);
      return Success('${urlOf(path)}token=secret-token');
    },
    connection: () async => kind,
    files: exportFiles,
    fetcher: fetcher,
    openZip: (path) => openZip(path),
    freeBytes: () async => free,
    clock: () => DateTime(2026, 12, 24, 10),
  );

  /// Files left under `exports/`.
  List<String> get leftovers {
    final dir = Directory('${temp.path}/exports');
    if (!dir.existsSync()) return [];
    return [
      for (final f in dir.listSync(recursive: true).whereType<File>())
        f.path.substring(dir.path.length + 1),
    ];
  }

  void dispose() {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  }
}
