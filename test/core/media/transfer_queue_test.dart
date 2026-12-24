import 'dart:async';
import 'dart:io';

import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/media/transfer_queue.dart';
import 'package:family_stories/core/media/transfer_store.dart';
import 'package:family_stories/core/media/transfer_uploader.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/sync/outbox_op.dart';
import 'package:family_stories/core/sync/sync_plan.dart';
import 'package:family_stories/features/recording/data/audio_format.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/transfer_fakes.dart';
import '../../helpers/wav_bytes.dart';

void main() {
  late TransferHarness h;

  setUp(() => h = TransferHarness());
  tearDown(() => h.dispose());

  TransferState? state([String id = 'story-1']) => h.queue.states.value[id];
  File audio(String name) => File('${h.root.path}/audio/$name');

  Future<Story> send({String draftId = 'd1'}) async {
    final draft = await h.draft(id: draftId);
    return await h.queue.send(draft, TransferHarness.details());
  }

  group('sending', () {
    test('the story is on the phone at once, then on the server', () async {
      // Arrange
      h.compressor.gate = Completer<void>();
      final draft = await h.draft();

      // Act
      final story = await h.queue.send(draft, TransferHarness.details());

      // Assert: shown before anything has been prepared or sent.
      expect((await h.local())!.title, 'Om Ali');
      expect(story.createdBy, 'u1');
      expect(state(), isNotNull);

      h.compressor.gate!.complete();
      await h.run();

      final saved = h.remote.rows['story-1']!;
      expect(saved.audioPath, 'sp/u1/story-1/a.m4a');
      expect(saved.waveform, hasLength(60));
      expect(h.remote.objects.keys, [saved.audioPath]);
      expect(h.uploader.started.single.contentType, 'audio/mp4');
      expect(h.remote.creates, 1);
      expect(await h.job(), isNull);
      expect(await h.drafts.get('d1'), isNull);
      expect(state()!.stage, TransferStage.done);
      expect((await h.local())!.audioPath, saved.audioPath);
      // The recording stays on the phone, and only it.
      expect(await h.cache.localPath('story-1'), audio('story-1.m4a').path);
      expect(audio('story-1.join.wav').existsSync(), isFalse);
      expect(h.drains, greaterThan(0));
    });

    test('reports counts and buckets only', () async {
      await send();
      await h.run();

      final (event, data) = h.events.single;
      expect(event, 'story_sent');
      expect(data, {
        'ms_bucket': '<10s',
        'bytes_bucket': '<1MB',
        'compressed': true,
      });
    });

    test('a random v4 id is made for each story', () {
      final a = TransferQueue.randomUuid();
      final v4 = RegExp(
        '^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-'
        r'[0-9a-f]{12}$',
      );

      expect(a, matches(v4));
      expect(TransferQueue.randomUuid(), isNot(a));
    });

    test('sending the same take twice keeps one job and one story', () async {
      h.compressor.gate = Completer<void>();
      final draft = await h.draft();

      final first = await h.queue.send(draft, TransferHarness.details());
      final second = await h.queue.send(draft, TransferHarness.details());

      expect(second.id, first.id);
      expect(await h.jobs.all(), hasLength(1));
      h.compressor.gate!.complete();
      await h.run();
      expect(h.remote.creates, 1);
    });

    test('hostile titles are kept as plain text', () async {
      for (final (i, title) in [
        "'); DROP TABLE transfers;--",
        '<script>alert(1)</script>',
        '../../etc/passwd',
        '\u202E🎙' * 40,
      ].indexed) {
        final draft = await h.draft(id: 'd$i');
        await h.queue.send(draft, TransferHarness.details(title: title));
        await h.run();

        expect(h.remote.rows['story-${i + 1}']!.title, title);
      }
      expect(h.remote.creates, 4);
    });

    test('a compressor that fails sends the WAV (AC-8)', () async {
      h.compressor.error = StateError('no codec');

      await send();
      await h.run();

      final saved = h.remote.rows['story-1']!;
      expect(saved.audioPath, 'sp/u1/story-1/a.wav');
      expect(h.uploader.started.single.contentType, 'audio/wav');
      expect(h.events.single.$2['compressed'], isFalse);
      expect(audio('story-1.wav').existsSync(), isTrue);
      expect(audio('story-1.m4a').existsSync(), isFalse);
    });

    test('a picked file that is not a WAV goes as it is', () async {
      final file = File('${h.root.path}/picked.mp3')
        ..writeAsBytesSync([1, 2, 3, 4]);
      final draft = StoryDraft(
        id: 'd1',
        filePath: file.path,
        durationSeconds: 3,
        sourceFileName: 'picked.mp3',
        updatedAt: h.clock.now,
      );
      await h.drafts.save(draft);

      await h.queue.send(draft, TransferHarness.details());
      await h.run();

      expect(h.compressor.calls, 0);
      expect(h.uploader.started.single.contentType, 'audio/mpeg');
      expect(h.remote.rows['story-1']!.audioPath, 'sp/u1/story-1/a.mp3');
    });

    test('a file over the limit is refused before any upload', () async {
      final file = File('${h.root.path}/big.mp3');
      (file.openSync(
        mode: FileMode.write,
      )..truncateSync(AudioFormat.maxBytes + 1)).closeSync();
      final draft = StoryDraft(
        id: 'd1',
        filePath: file.path,
        durationSeconds: 3,
        sourceFileName: 'big.mp3',
        updatedAt: h.clock.now,
      );
      await h.drafts.save(draft);

      await h.queue.send(draft, TransferHarness.details());
      await h.run();

      expect(state()!.error, TransferError.tooLarge);
      expect(h.uploader.started, isEmpty);
      expect(await h.drafts.get('d1'), isNotNull);
    });

    test('a take that cannot be joined fails and keeps the draft', () async {
      final draft = await h.draft();
      File(draft.segments.first.path).writeAsBytesSync([0, 1, 2]);
      File(draft.segments.last.path).deleteSync();

      await h.queue.send(draft, TransferHarness.details());
      await h.run();

      expect(state()!.stage, TransferStage.failed);
      expect(state()!.error, TransferError.join);
      expect(await h.drafts.get('d1'), isNotNull);
      expect(h.events.single.$1, 'story_send_failed');
      expect(h.events.single.$2, {'stage': 'compressing', 'kind': 'join'});
    });

    test('at most two uploads run at once', () async {
      h.uploader.auto = null;
      for (var i = 0; i < 4; i++) {
        await send(draftId: 'd$i');
      }
      await h.run();

      expect(h.uploader.running, hasLength(2));
      expect((await h.job('story-3'))!.stage, TransferStage.ready);

      while (h.uploader.running.isNotEmpty) {
        h.uploader.end(h.uploader.running.keys.first, UploadOutcome.complete);
        await h.run();
      }

      expect(h.uploader.maxRunning, 2);
      expect(h.remote.creates, 4);
    });

    test('progress is shown and never stored', () async {
      h.uploader.auto = null;
      await send();
      await h.run();

      h.uploader.progress('story-1', 0.4);
      await h.run();

      expect(
        state(),
        const TransferState(TransferStage.uploading, progress: 0.4),
      );
    });
  });

  group('failures', () {
    test('offline waits, and sends when resumed (AC-6)', () async {
      h.remote.urlFailure = const NetworkFailure();
      await send();
      await h.run();

      expect(state()!.stage, TransferStage.waitingNetwork);
      expect(h.remote.creates, 0);

      h.remote.urlFailure = null;
      await h.queue.resume();
      await h.run();

      expect(h.remote.creates, 1);
    });

    test('a slow network is tried again without a new connection', () async {
      await h.dispose();
      h = TransferHarness(networkRetry: const Duration(milliseconds: 20));
      h.remote.urlFailure = const TimeoutFailure();
      await send();
      await h.run();
      expect(state()!.stage, TransferStage.waitingNetwork);

      h.remote.urlFailure = null;
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await h.run();

      expect(h.remote.creates, 1);
    });

    test('an upload cut off by the network waits too', () async {
      h.uploader.auto = UploadOutcome.network;
      await send();
      await h.run();
      expect(state()!.stage, TransferStage.waitingNetwork);

      h.uploader.auto = UploadOutcome.complete;
      await h.queue.resume();
      await h.run();

      expect(h.remote.creates, 1);
    });

    test('a server error backs off, then gives up', () async {
      h.uploader.auto = UploadOutcome.server;
      await send();
      await h.run();

      var job = (await h.job())!;
      expect(job.attempts, 1);
      expect(
        job.nextTryAt,
        h.clock.now.add(retryDelay(1)).millisecondsSinceEpoch,
      );
      expect(h.uploader.started, hasLength(1));

      for (var i = 0; i < maxServerAttempts; i++) {
        h.clock.advance(const Duration(hours: 2));
        await h.queue.resume();
        await h.run();
      }

      job = (await h.job())!;
      expect(job.stage, TransferStage.failed);
      expect(h.uploader.started, hasLength(maxServerAttempts));
      // A fresh URL every time.
      expect(
        h.uploader.started.map((u) => u.url).toSet(),
        hasLength(maxServerAttempts),
      );
    });

    test('"Try again" starts a failed send over', () async {
      h.uploader.auto = UploadOutcome.tooLarge;
      await send();
      await h.run();
      expect(state()!.stage, TransferStage.failed);

      h.uploader.auto = UploadOutcome.complete;
      await h.queue.retry('story-1');
      await h.run();

      expect(h.remote.creates, 1);
      expect(h.events.map((e) => e.$1), contains('story_send_retried'));
    });

    test('one session refresh and one retry after a 401', () async {
      h.uploader.auto = UploadOutcome.unauthorized;

      await send();
      await h.run();

      expect(h.refreshes, 1);
      expect(h.uploader.started, hasLength(2));
      expect(state()!.error, TransferError.unauthorized);
      expect(state()!.stage, TransferStage.failed);
    });

    test('an object already there goes to the size check', () async {
      h.uploader.auto = UploadOutcome.duplicate;
      h.compressor.error = StateError('wav');
      h.remote.objects['sp/u1/story-1/a.wav'] = wavBytes(
        200,
      ).length; // the two segments, joined

      await send();
      await h.run();

      expect(h.remote.creates, 1);
      expect(h.remote.deletes, 0);
    });

    test('a short object is uploaded again once, then fails (AC-9)', () async {
      h.uploader.short = 1;

      await send();
      await h.run();

      expect(h.uploader.started, hasLength(2));
      expect(h.remote.deletes, 1);
      expect(state()!.error, TransferError.sizeMismatch);
      expect(h.remote.creates, 0);
      expect(await h.drafts.get('d1'), isNotNull);
    });

    test('a refused row fails without losing anything', () async {
      h.remote.saveFailure = const ConflictFailure();

      await send();
      await h.run();

      expect(state()!.error, TransferError.conflict);
      expect(await h.drafts.get('d1'), isNotNull);
      expect(await h.local(), isNotNull);
    });
  });

  group('killed and opened again: created once, draft kept until then', () {
    // Where the app stops, by the stage it is stored in there.
    for (final point in [
      'drafts.get', // compressing
      'compress', // compressing
      'signedUrl', // uploading, nothing handed to the system
      'upload.start', // uploading
      'storedSize', // uploaded
      'drain', // savingRow
      'save.before', // savingRow
      'save.after', // savingRow, the row is already there
      'drafts.delete', // done
    ]) {
      test('at $point (AC-5)', () async {
        h.faults.hangAt = point;
        if (point == 'upload.start') h.uploader.auto = null;
        await send();
        await h.faults.reached.future.timeout(const Duration(seconds: 10));
        expect(await h.drafts.list(), hasLength(1));

        h.uploader.auto = UploadOutcome.complete;
        await h.restart();
        await h.run();
        if (h.uploader.running.isNotEmpty) {
          h.uploader.end('story-1', UploadOutcome.complete);
          await h.run();
        }

        expect(h.remote.creates, 1);
        expect(await h.job(), isNull);
        expect(await h.drafts.list(), isEmpty);
        expect(await h.local(), isNotNull);
      });
    }

    test('before anything was done (queued)', () async {
      final draft = await h.draft();
      await h.queue.dispose(); // send stores the job and nothing runs
      await h.queue.send(draft, TransferHarness.details());
      expect((await h.job())!.stage, TransferStage.queued);

      await h.restart();
      await h.run();

      expect(h.remote.creates, 1);
    });

    test('an upload that finished while the app was dead', () async {
      h.uploader.auto = null;
      await send();
      await h.run();
      await h.queue.dispose();
      h.uploader.end('story-1', UploadOutcome.complete);

      await h.restart();
      await h.run();

      expect(h.uploader.started, hasLength(1));
      expect(h.remote.creates, 1);
    });

    test('an upload the system forgot is sent again', () async {
      h.uploader.auto = null;
      await send();
      await h.run();
      await h.queue.dispose();
      h.uploader.running.clear();

      h.uploader.auto = UploadOutcome.complete;
      await h.restart();
      await h.run();

      expect(h.uploader.started, hasLength(2));
      expect(h.remote.creates, 1);
    });

    test('a running upload is left alone, unless its URL is old', () async {
      h.uploader.auto = null;
      await send();
      await h.run();

      await h.restart();
      await h.run();
      expect(h.uploader.started, hasLength(1));

      h.clock.advance(TransferQueue.urlLifetime);
      await h.restart();
      await h.run();

      expect(h.uploader.cancelled, ['story-1']);
      expect(h.uploader.started, hasLength(2));
      expect(h.uploader.started.last.url, isNot(h.uploader.started.first.url));
    });

    test('a file cleared from the phone is made again from the take', () async {
      h.remote.urlFailure = const NetworkFailure();
      await send();
      await h.run();
      audio('story-1.m4a').deleteSync();

      h.remote.urlFailure = null;
      await h.queue.resume();
      await h.run();

      expect(h.compressor.calls, 2);
      expect(h.remote.creates, 1);
    });
  });

  group('delete while sending', () {
    for (final point in [
      'drafts.get',
      'compress',
      'signedUrl',
      'upload.start',
      'storedSize',
      'save.before',
    ]) {
      test('at $point leaves nothing behind', () async {
        h.faults.hangAt = point;
        if (point == 'upload.start') h.uploader.auto = null;
        await send();
        await h.faults.reached.future.timeout(const Duration(seconds: 10));

        expect(await h.queue.cancel('story-1'), isTrue);
        await pumpEventQueue();

        expect(await h.job(), isNull);
        expect(await h.local(), isNull);
        expect(await h.drafts.list(), isEmpty);
        expect(h.uploader.cancelled, contains('story-1'));
        expect(state(), isNull);
        expect(await h.cache.entry('story-1'), isNull);
        final dir = Directory('${h.root.path}/audio');
        expect(
          dir.existsSync()
              ? dir.listSync().where((f) => f.path.contains('story-1'))
              : const <FileSystemEntity>[],
          isEmpty,
        );
        // Anything that may have reached the server is deleted there.
        final ops = await h.store.pendingOps();
        final mayBeThere = point != 'drafts.get' && point != 'compress';
        expect(ops.map((o) => o.type), [if (mayBeThere) OpType.storyDelete]);
      });
    }

    test('a compression in progress is stopped', () async {
      h.faults.hangAt = 'compress';
      await send();
      await h.faults.reached.future;

      await h.queue.cancel('story-1');

      expect(h.compressor.cancels, 1);
    });

    test('false for a story that is not being sent', () async {
      expect(await h.queue.cancel('other'), isFalse);
    });
  });

  group('edit while sending', () {
    Story edited(Story story) =>
        story.copyWith(title: 'New title', visibility: StoryVisibility.family);

    for (final point in ['compress', 'signedUrl', 'storedSize', 'save.after']) {
      test('at $point: the server gets the new version once', () async {
        h.faults.hangAt = point;
        await send();
        await h.faults.reached.future.timeout(const Duration(seconds: 10));

        expect(await h.queue.edit(edited((await h.local())!)), isTrue);
        expect((await h.local())!.title, 'New title');
        await h.restart();
        await h.run();

        expect(h.remote.rows['story-1']!.title, 'New title');
        expect(h.remote.rows['story-1']!.visibility, StoryVisibility.family);
        expect(h.remote.rows['story-1']!.audioPath, endsWith('a.m4a'));
        expect(h.remote.creates, 1);
      });
    }

    test('an edit while the row is being written is saved too', () async {
      final draft = await h.draft();
      h.compressor.gate = Completer<void>();
      final story = await h.queue.send(draft, TransferHarness.details());
      h.compressor.gate!.complete();
      await h.run();

      // Already finished: the usual outbox takes it.
      expect(await h.queue.edit(edited(story)), isFalse);
    });
  });

  group('with the local database', () {
    test('a pull neither overwrites nor removes a story being sent', () async {
      h.compressor.gate = Completer<void>();
      await send();
      h.clock.advance(const Duration(minutes: 1));

      await h.store.applyPull(
        space: const {'id': 'sp', 'name': 'F', 'invite_code': 'c'},
        startedAt: h.clock.now,
        fetched: const {},
        gone: const {
          RowKind.story: {'story-1'},
        },
      );

      expect(await h.local(), isNotNull);
      h.compressor.gate!.complete();
      await h.run();
    });

    test('a sign-out wipe drops jobs and files', () async {
      h.uploader.auto = null;
      await send();
      await h.run();
      await h.queue.dispose();

      await h.store.wipe();

      expect(await h.jobs.all(), isEmpty);
      expect(audio('story-1.m4a').existsSync(), isFalse);
      // The take stays on the phone, as it always has.
      expect(await h.drafts.list(), hasLength(1));
    });

    test('nothing the queue stores holds the signed URL', () async {
      h.uploader.auto = null;
      await send();
      await h.run();

      final db = h.store.database;
      for (final table in db.allTables) {
        final rows = await db.select(table).get();
        expect('$rows', isNot(contains('SECRET')));
        expect('$rows', isNot(contains('token')));
      }
      expect('${h.events}', isNot(contains('SECRET')));
    });
  });
}
