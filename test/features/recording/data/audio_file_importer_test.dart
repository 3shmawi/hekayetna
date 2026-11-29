import 'dart:io';

import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/recording/data/audio_file_importer.dart';
import 'package:family_stories/features/recording/data/audio_file_picker.dart';
import 'package:family_stories/features/recording/data/audio_format.dart';
import 'package:family_stories/features/recording/data/file_draft_store.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

PickedAudioFile _file(String name, List<int> bytes, {int? size}) =>
    PickedAudioFile(
      name: name,
      sizeBytes: size ?? bytes.length,
      openRead: () => Stream.value(bytes),
    );

void main() {
  late Directory dir;
  late FileDraftStore store;
  Duration? probed;
  final now = DateTime(2026, 11, 29, 10);

  AudioFileImporter importer() => AudioFileImporter(
    drafts: store,
    probe: (_) async => probed,
    now: () => now,
  );

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('upload_test');
    store = FileDraftStore(directoryPath: dir.path);
    probed = const Duration(minutes: 3, seconds: 12);
  });

  tearDown(() async {
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  group('AudioFormat', () {
    test('accepts the bucket formats, case-insensitively', () {
      expect(AudioFormat.fromPath('Sitto.MP3'), AudioFormat.mp3);
      expect(AudioFormat.fromPath('/a/b/story.m4a'), AudioFormat.m4a);
      expect(AudioFormat.fromPath('voice.wav'), AudioFormat.wav);
      expect(AudioFormat.mp3.contentType, 'audio/mpeg');
      expect(AudioFormat.m4a.contentType, 'audio/mp4');
    });

    test('refuses other or missing extensions', () {
      for (final name in [
        'photo.jpg',
        'notes.txt',
        'voice.ogg',
        'no-extension',
        'trailing.',
        'evil.mp3.exe',
        '',
      ]) {
        expect(AudioFormat.fromPath(name), isNull, reason: name);
      }
    });

    test('a recorded take with an unknown name is treated as m4a', () {
      expect(AudioFormat.ofTake('/drafts/take'), AudioFormat.m4a);
      expect(AudioFormat.ofTake('/drafts/story.wav'), AudioFormat.wav);
    });
  });

  test('imports a playable file as a finished upload draft', () async {
    final result = await importer().import(
      _file('Sitto ramadan.mp3', List.filled(2048, 7)),
      narratorPersonId: 'p-sitto',
      topic: 'ramadan_eid_traditions',
    );

    final draft = (result as Success<StoryDraft>).value;
    expect(draft.isUpload, isTrue);
    expect(draft.sourceFileName, 'Sitto ramadan.mp3');
    expect(draft.status, DraftStatus.finished);
    expect(draft.narratorPersonId, 'p-sitto');
    expect(draft.topic, 'ramadan_eid_traditions');
    expect(draft.duration, const Duration(minutes: 3, seconds: 12));
    expect(draft.segments.single.path, endsWith('.mp3'));
    expect(File(draft.segments.single.path).lengthSync(), 2048);

    // It is in the store, so the save screen and recovery can find it.
    final stored = await store.get(draft.id);
    expect(stored?.sourceFileName, 'Sitto ramadan.mp3');
  });

  test('refuses an unsupported type before copying anything', () async {
    final result = await importer().import(_file('song.ogg', [1, 2, 3]));
    expect(
      (result as Failed).failure,
      isA<AudioFileFailure>().having(
        (f) => f.reason,
        'reason',
        AudioFileFailureReason.unsupportedType,
      ),
    );
    expect(await store.list(), isEmpty);
  });

  test('refuses a file over 100 MB by its reported size', () async {
    final result = await importer().import(
      _file('long.wav', [1], size: AudioFormat.maxBytes + 1),
    );
    expect(
      ((result as Failed).failure as AudioFileFailure).reason,
      AudioFileFailureReason.tooLarge,
    );
    expect(await store.list(), isEmpty);
  });

  test('a file that cannot be played leaves no draft and no copy', () async {
    probed = null;
    final result = await importer().import(_file('broken.m4a', [1, 2, 3]));
    expect(
      ((result as Failed).failure as AudioFileFailure).reason,
      AudioFileFailureReason.unreadable,
    );
    expect(await store.list(), isEmpty);
    final leftovers = dir
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.m4a'));
    expect(leftovers, isEmpty);
  });

  test('an empty file is refused as unreadable', () async {
    final result = await importer().import(_file('empty.aac', const []));
    expect(
      ((result as Failed).failure as AudioFileFailure).reason,
      AudioFileFailureReason.unreadable,
    );
  });

  test('a zero-length recording is refused as unreadable', () async {
    probed = Duration.zero;
    final result = await importer().import(_file('silent.wav', [1, 2]));
    expect(
      ((result as Failed).failure as AudioFileFailure).reason,
      AudioFileFailureReason.unreadable,
    );
  });

  test('hostile names are stored as plain text, never as paths', () async {
    const hostile = '../../etc/passwd<script>.mp3';
    final result = await importer().import(_file(hostile, [1, 2, 3]));
    final draft = (result as Success<StoryDraft>).value;
    expect(draft.sourceFileName, hostile);
    // The copy lives inside the drafts folder whatever the name says.
    expect(draft.segments.single.path, startsWith(dir.path));
    expect(draft.segments.single.path, isNot(contains('passwd')));
  });

  test('StoryDraft keeps sourceFileName through JSON', () {
    final draft = StoryDraft(
      id: 'upload-1',
      updatedAt: now,
      segments: const [
        DraftSegment(path: '/d/a.mp3', durationMs: 1000, closed: true),
      ],
      status: DraftStatus.finished,
      sourceFileName: 'Giddu.mp3',
    );
    final back = StoryDraft.fromJson(draft.toJson());
    expect(back.sourceFileName, 'Giddu.mp3');
    expect(back.isUpload, isTrue);
    // A recorded take is not an upload.
    final recorded = StoryDraft.fromJson({
      'id': 'draft-1',
      'filePath': '/d/a.wav',
      'durationSeconds': 3,
      'updatedAt': now.toIso8601String(),
    });
    expect(recorded.isUpload, isFalse);
  });
}
