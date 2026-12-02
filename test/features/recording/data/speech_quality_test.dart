import 'dart:io';

import 'package:family_stories/features/recording/data/file_draft_store.dart';
import 'package:family_stories/features/recording/data/memory_draft_store.dart';
import 'package:family_stories/features/recording/data/segment_joiner.dart';
import 'package:family_stories/features/recording/data/segment_recorder.dart';
import 'package:family_stories/features/recording/data/segmented_recorder_service.dart';
import 'package:family_stories/features/recording/data/wav_repair.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record/record.dart';

import '../../../helpers/wav_bytes.dart';
import '../../segmented_recorder_service_test.dart' show FakeSegmentRecorder;

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('speech_q'));
  tearDown(() => dir.deleteSync(recursive: true));

  group('capture format', () {
    test('the plugin config is 16 kHz mono 16-bit WAV', () {
      final c = RecordSegmentRecorder.configFor(SegmentFormat.speech);
      expect(c.encoder, AudioEncoder.wav);
      expect(c.sampleRate, 16000);
      expect(c.numChannels, 1);
    });

    test('a new draft starts at 16 kHz mono and keeps it on resume', () async {
      final recorder = FakeSegmentRecorder();
      final service = SegmentedRecorderService(
        draftStore: MemoryDraftStore(),
        recorder: recorder,
      );
      await service.start(draftId: 'd1');
      await service.pause();
      await service.resume();
      expect(recorder.startedFormats, hasLength(2));
      for (final f in recorder.startedFormats) {
        expect(f?.sampleRate, 16000);
        expect(f?.channels, 1);
      }
      await service.dispose();
    });

    test('continuing a 44.1 kHz draft records at 44.1 kHz', () async {
      final seg = File('${dir.path}/old.wav')..writeAsBytesSync(wavBytes(3000));
      final store = MemoryDraftStore();
      await store.save(
        StoryDraft(
          id: 'old',
          updatedAt: DateTime(2026),
          status: DraftStatus.interrupted,
          segments: [
            DraftSegment(path: seg.path, durationMs: 3000, closed: true),
          ],
        ),
      );
      final recorder = FakeSegmentRecorder();
      final service = SegmentedRecorderService(
        draftStore: store,
        recorder: recorder,
      );
      await service.continueDraft('old');
      await service.pause();
      await service.resume();
      expect(recorder.startedFormats, hasLength(2));
      for (final f in recorder.startedFormats) {
        expect(f?.sampleRate, 44100);
        expect(f?.channels, 1);
      }
      await service.dispose();
    });

    test('continuing a stereo 48 kHz draft keeps rate and channels', () async {
      final seg = File('${dir.path}/old.wav')
        ..writeAsBytesSync(wavBytes(1000, sampleRate: 48000, channels: 2));
      final store = MemoryDraftStore();
      await store.save(
        StoryDraft(
          id: 'old',
          updatedAt: DateTime(2026),
          status: DraftStatus.interrupted,
          segments: [
            DraftSegment(path: seg.path, durationMs: 1000, closed: true),
          ],
        ),
      );
      final recorder = FakeSegmentRecorder();
      final service = SegmentedRecorderService(
        draftStore: store,
        recorder: recorder,
      );
      await service.continueDraft('old');
      expect(recorder.startedFormats.single?.sampleRate, 48000);
      expect(recorder.startedFormats.single?.channels, 2);
      await service.dispose();
    });
  });

  group('16 kHz files', () {
    test('the joiner joins a multi-segment 16 kHz take', () async {
      final a = File('${dir.path}/a.wav')
        ..writeAsBytesSync(wavBytes(2000, sampleRate: 16000));
      final b = File('${dir.path}/b.wav')
        ..writeAsBytesSync(wavBytes(1000, sampleRate: 16000));
      final out = await SegmentJoiner.join([
        DraftSegment(path: a.path, durationMs: 2000, closed: true),
        DraftSegment(path: b.path, durationMs: 1000, closed: true),
      ], '${dir.path}/story.wav');
      final layout = (await WavRepair.layout(File(out)))!;
      expect(layout.sampleRate, 16000);
      expect(layout.dataBytes, 32000 * 3);
      expect(File(out).lengthSync(), 44 + 32000 * 3);
    });

    test('the joiner still refuses mixed rates', () async {
      final a = File('${dir.path}/a.wav')
        ..writeAsBytesSync(wavBytes(1000, sampleRate: 16000));
      final b = File('${dir.path}/b.wav')..writeAsBytesSync(wavBytes(1000));
      expect(
        SegmentJoiner.join([
          DraftSegment(path: a.path, durationMs: 1000, closed: true),
          DraftSegment(path: b.path, durationMs: 1000, closed: true),
        ], '${dir.path}/story.wav'),
        throwsA(isA<FileSystemException>()),
      );
    });

    test('repair measures duration from the file own rate', () async {
      final f = File('${dir.path}/a.wav')
        ..writeAsBytesSync(wavBytes(2500, sampleRate: 16000));
      expect((await WavRepair.repair(f))!.durationMs, 2500);
    });

    test('the index rebuild uses each file own rate', () async {
      final root = Directory('${dir.path}/drafts')..createSync();
      File('${root.path}/d1/seg-001-1.wav')
        ..createSync(recursive: true)
        ..writeAsBytesSync(wavBytes(4000, sampleRate: 16000));
      File('${root.path}/d1/seg-002-2.wav').writeAsBytesSync(wavBytes(2000));
      File('${root.path}/drafts.json').writeAsStringSync('{not json');
      final store = FileDraftStore(directoryPath: root.path);
      final d = (await store.list()).single;
      expect(d.segments.map((s) => s.durationMs), [4000, 2000]);
    });
  });
}
