import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:family_stories/core/device/screen_awake.dart';
import 'package:family_stories/features/recording/data/memory_draft_store.dart';
import 'package:family_stories/features/recording/data/recorder_service.dart';
import 'package:family_stories/features/recording/data/segmented_recorder_service.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../segmented_recorder_service_test.dart' show FakeSegmentRecorder;

void main() {
  late MemoryDraftStore store;
  late FakeScreenAwake awake;

  setUp(() {
    store = MemoryDraftStore();
    awake = FakeScreenAwake();
  });

  SegmentedRecorderService make(FakeAsync async, FakeSegmentRecorder rec) =>
      SegmentedRecorderService(
        draftStore: store,
        recorder: rec,
        now: async.getClock(DateTime.utc(2026, 11, 30, 12)).now,
        screenAwake: awake,
      );

  test('a failed rotation start keeps the closed segment duration', () {
    fakeAsync((async) {
      late final FakeSegmentRecorder rec;
      rec = FakeSegmentRecorder(
        // The first start works, every later one fails (iOS in background).
        onStart: (_) async {
          if (rec.startedPaths.length > 1) throw StateError('no session');
        },
      );
      final service = make(async, rec);
      unawaited(service.start(draftId: 'd1'));
      async
        ..flushMicrotasks()
        ..elapse(const Duration(seconds: 31))
        ..flushMicrotasks();

      expect(service.state.status, RecorderStatus.paused);
      expect(service.state.error, RecorderService.recordingFailedError);
      expect(service.state.segments, hasLength(1));
      expect(service.state.segments.single.closed, isTrue);
      expect(service.state.segments.single.durationMs, closeTo(30000, 500));
      expect(service.state.elapsed.inMilliseconds, closeTo(30000, 500));

      StoryDraft? draft;
      unawaited(store.get('d1').then((d) => draft = d));
      async.flushMicrotasks();
      expect(draft!.segments, hasLength(1));
      expect(draft!.segments.single.durationMs, closeTo(30000, 500));
      unawaited(service.dispose());
      async.flushMicrotasks();
    });
  });

  test('background: no rotation, one segment grows; foreground rotates', () {
    fakeAsync((async) {
      final rec = FakeSegmentRecorder();
      final service = make(async, rec);
      unawaited(service.start(draftId: 'd1'));
      async.flushMicrotasks();
      service.setForeground(false);
      async
        ..elapse(const Duration(seconds: 100))
        ..flushMicrotasks();
      expect(rec.startedPaths, hasLength(1));
      expect(service.state.status, RecorderStatus.recording);
      expect(service.state.segments, hasLength(1));
      expect(service.state.segments.single.durationMs, closeTo(100000, 500));
      expect(service.state.elapsed.inSeconds, 100);

      service.setForeground(true);
      async
        ..elapse(const Duration(milliseconds: 300))
        ..flushMicrotasks();
      expect(rec.startedPaths, hasLength(2));
      expect(service.state.segments, hasLength(2));
      expect(service.state.segments.first.durationMs, closeTo(100000, 500));

      // Stop after the long stretch: duration equals wall time.
      async.elapse(const Duration(seconds: 10));
      unawaited(service.stop());
      async.flushMicrotasks();
      expect(service.state.elapsed.inMilliseconds, closeTo(110300, 500));
      unawaited(service.dispose());
      async.flushMicrotasks();
    });
  });

  test('stop after a long background stretch equals the wall time', () {
    fakeAsync((async) {
      final service = make(async, FakeSegmentRecorder());
      unawaited(service.start(draftId: 'd1'));
      async.flushMicrotasks();
      service.setForeground(false);
      async.elapse(const Duration(minutes: 20));
      unawaited(service.stop());
      async.flushMicrotasks();
      expect(service.state.elapsed.inMilliseconds, closeTo(1200000, 500));
      unawaited(service.dispose());
      async.flushMicrotasks();
    });
  });

  test('screen stays awake only while recording', () {
    fakeAsync((async) {
      final service = make(async, FakeSegmentRecorder());
      unawaited(service.start(draftId: 'd1'));
      async.flushMicrotasks();
      expect(awake.calls, [true]);
      unawaited(service.pause());
      async.flushMicrotasks();
      expect(awake.calls, [true, false]);
      unawaited(service.resume());
      async.flushMicrotasks();
      expect(awake.calls, [true, false, true]);
      unawaited(service.stop());
      async.flushMicrotasks();
      expect(awake.calls, [true, false, true, false]);
      unawaited(service.dispose());
      async.flushMicrotasks();
    });
  });

  test('screen released on discard and on a mid-take failure', () {
    fakeAsync((async) {
      final service = make(async, FakeSegmentRecorder());
      unawaited(service.start(draftId: 'd1'));
      async.flushMicrotasks();
      unawaited(service.discard());
      async.flushMicrotasks();
      expect(awake.calls, [true, false]);
      unawaited(service.dispose());
      async.flushMicrotasks();
    });
    fakeAsync((async) {
      awake.calls.clear();
      late final FakeSegmentRecorder rec;
      rec = FakeSegmentRecorder(
        onStart: (_) async {
          if (rec.startedPaths.length > 1) throw StateError('x');
        },
      );
      final service = make(async, rec);
      unawaited(service.start(draftId: 'd2'));
      async
        ..flushMicrotasks()
        ..elapse(const Duration(seconds: 31))
        ..flushMicrotasks();
      expect(awake.calls, [true, false]);
      unawaited(service.dispose());
      async.flushMicrotasks();
    });
  });
}
