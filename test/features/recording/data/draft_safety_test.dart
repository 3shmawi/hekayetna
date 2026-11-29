import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:family_stories/features/recording/data/draft_recovery.dart';
import 'package:family_stories/features/recording/data/file_draft_store.dart';
import 'package:family_stories/features/recording/data/memory_draft_store.dart';
import 'package:family_stories/features/recording/data/recorder_service.dart';
import 'package:family_stories/features/recording/data/segment_recorder.dart';
import 'package:family_stories/features/recording/data/segmented_recorder_service.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _json(String id) => StoryDraft(
  id: id,
  filePath: '/x/$id.wav',
  durationSeconds: 5,
  updatedAt: DateTime(2026, 11, 23),
).toJson();

Uint8List _wav(int ms) {
  final pcm = 44100 * 2 * ms ~/ 1000;
  return ByteData(44 + pcm).buffer.asUint8List();
}

class _FakeRecorder implements SegmentRecorder {
  final startedPaths = <String>[];

  /// 1-based number of the `start` call that throws.
  int? failStartAt;
  @override
  Stream<SegmentStopReason> get unexpectedStops => const Stream.empty();
  @override
  Stream<double> get levels => const Stream.empty();
  @override
  Future<bool> hasPermission() async => true;
  @override
  Future<void> start(String path) async {
    startedPaths.add(path);
    if (failStartAt == startedPaths.length) throw StateError('mic busy');
  }

  @override
  Future<String?> stop() async => null;
  @override
  Future<void> dispose() async {}
}

class _GatedStore extends MemoryDraftStore {
  Completer<void>? gate;
  @override
  Future<String> newSegmentPath(String draftId) async {
    final g = gate;
    if (g != null) await g.future;
    return await super.newSegmentPath(draftId);
  }
}

class _ThrowingStore extends MemoryDraftStore {
  @override
  Future<List<StoryDraft>> list() async => throw const FormatException('bad');
}

void main() {
  group('FileDraftStore safety', () {
    late Directory dir;
    late FileDraftStore store;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('draft_safety');
      store = FileDraftStore(directoryPath: dir.path);
    });
    tearDown(() async {
      if (dir.existsSync()) await dir.delete(recursive: true);
    });

    test(
      'a corrupt file is quarantined and the index rebuilt from disk',
      () async {
        final seg = File('${dir.path}/d-keep/seg-001-1.wav')
          ..createSync(recursive: true)
          ..writeAsBytesSync(_wav(2000));
        File('${dir.path}/drafts.json').writeAsStringSync('{not json');
        final all = await store.list();
        expect(all.map((d) => d.id), ['d-keep']);
        expect(all.single.status, DraftStatus.interrupted);
        expect(all.single.segments.single.path, seg.path);
        expect(all.single.segments.single.durationMs, 2000);
        final bad = dir.listSync().where((e) => e.path.contains('.bad-'));
        expect(bad, hasLength(1));
        await store.save(
          StoryDraft(id: 'new', updatedAt: DateTime(2026, 11, 24)),
        );
        expect(
          (await store.list()).map((d) => d.id),
          containsAll(['d-keep', 'new']),
        );
      },
    );

    test('one bad entry is skipped, the others are kept', () async {
      File('${dir.path}/drafts.json').writeAsStringSync(
        jsonEncode([
          _json('a'),
          {'id': 'broken', 'updatedAt': 'not-a-date'},
          _json('b'),
        ]),
      );
      expect((await store.list()).map((d) => d.id).toSet(), {'a', 'b'});
    });

    test('wrong-type entries do not throw', () async {
      File('${dir.path}/drafts.json').writeAsStringSync(
        jsonEncode([
          5,
          'text',
          null,
          {'id': 7, 'updatedAt': 3},
          {'id': 'x', 'updatedAt': '2026-01-01', 'segments': 'nope'},
          {'id': 'x', 'updatedAt': '2026-01-01', 'status': 'martian'},
          _json('ok'),
        ]),
      );
      expect((await store.list()).map((d) => d.id), ['ok']);
    });

    test('20 concurrent saves all land', () async {
      await Future.wait([
        for (var i = 0; i < 20; i++)
          store.save(
            StoryDraft(id: 'd$i', updatedAt: DateTime(2026, 11, i + 1)),
          ),
      ]);
      expect((await store.list()).map((d) => d.id).toSet(), {
        for (var i = 0; i < 20; i++) 'd$i',
      });
      expect(dir.listSync().where((e) => e.path.endsWith('.tmp')), isEmpty);
    });
  });

  group('DraftRecovery.runSafely', () {
    test('a throwing store never throws out of start-up', () async {
      expect(await DraftRecovery(_ThrowingStore()).runSafely(), isEmpty);
    });
  });

  group('SegmentedRecorderService safety', () {
    test('a double start makes exactly one draft', () async {
      final store = MemoryDraftStore();
      final recorder = _FakeRecorder();
      final service = SegmentedRecorderService(
        draftStore: store,
        recorder: recorder,
      );
      await Future.wait([
        service.start(draftId: 'a'),
        service.start(draftId: 'b'),
      ]);
      expect(recorder.startedPaths, hasLength(1));
      expect((await store.list()).map((d) => d.id), ['a']);
      await service.stop();
      await service.dispose();
    });

    test('a start failure becomes a visible failed state', () async {
      final recorder = _FakeRecorder()..failStartAt = 1;
      final service = SegmentedRecorderService(
        draftStore: MemoryDraftStore(),
        recorder: recorder,
      );
      await service.start(draftId: 'a');
      expect(service.state.status, RecorderStatus.failed);
      expect(service.state.error, RecorderService.recordingFailedError);
      await service.dispose();
    });

    test('a rotation failure pauses with an error and keeps the take', () {
      fakeAsync((async) {
        final store = MemoryDraftStore();
        final recorder = _FakeRecorder()..failStartAt = 2;
        final clock = async.getClock(DateTime.utc(2026, 11, 24, 12));
        final service = SegmentedRecorderService(
          draftStore: store,
          recorder: recorder,
          now: clock.now,
        );
        unawaited(service.start(draftId: 'd1'));
        async
          ..flushMicrotasks()
          ..elapse(const Duration(seconds: 31))
          ..flushMicrotasks();
        expect(service.state.status, RecorderStatus.paused);
        expect(service.state.error, RecorderService.recordingFailedError);
        StoryDraft? draft;
        unawaited(store.get('d1').then((d) => draft = d));
        async.flushMicrotasks();
        expect(draft!.status, DraftStatus.paused);
        expect(draft!.segments.first.closed, isTrue);
        unawaited(service.dispose());
        async.flushMicrotasks();
      });
    });

    test('stop during a rotation does not reopen the microphone', () {
      fakeAsync((async) {
        final store = _GatedStore();
        final recorder = _FakeRecorder();
        final clock = async.getClock(DateTime.utc(2026, 11, 24, 12));
        final service = SegmentedRecorderService(
          draftStore: store,
          recorder: recorder,
          now: clock.now,
        );
        unawaited(service.start(draftId: 'd1'));
        async.flushMicrotasks();
        store.gate = Completer<void>();
        async
          ..elapse(const Duration(seconds: 31))
          ..flushMicrotasks();
        unawaited(service.stop());
        async.flushMicrotasks();
        store.gate!.complete();
        async.flushMicrotasks();
        expect(service.state.status, RecorderStatus.stopped);
        expect(recorder.startedPaths, hasLength(1));
        unawaited(service.dispose());
        async.flushMicrotasks();
      });
    });
  });
}
