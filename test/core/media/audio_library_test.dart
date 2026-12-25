import 'dart:io';

import 'package:family_stories/core/local_db/local_database.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/media/audio_cache.dart';
import 'package:family_stories/core/media/audio_library.dart';
import 'package:family_stories/core/media/download_plan.dart';
import 'package:family_stories/core/network/connectivity.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/audio_fakes.dart';

void main() {
  late LibraryHarness h;

  setUp(() async {
    h = LibraryHarness();
    await h.store.bindUser('u1');
  });
  tearDown(() => h.dispose());

  /// Plays [id] and lets the download finish.
  Future<void> play(String id, {int bytes = 100}) async {
    await h.library.ensure(id);
    await h.run();
    h.downloader.complete(id, bytes: bytes);
    await h.run();
  }

  Future<File> own(String id) async {
    await h.cache.directory();
    final file = h.file(id)..writeAsBytesSync(List.filled(100, 2));
    await h.cache.registerOwn(id, file);
    return file;
  }

  group('playing', () {
    test('AC-1: a played story is kept and plays from the phone', () async {
      await h.story('s1');

      await play('s1');

      expect(await h.cache.localPath('s1'), h.file('s1').path);
      expect((await h.cache.entry('s1'))!.source, AudioCache.downloaded);
      expect(h.downloader.started.single.wifiOnly, isFalse);
      expect(h.events.single.$1, 'audio_cached');
      expect(h.events.single.$2, {'source': 'played', 'bytes_bucket': '<=1MB'});
    });

    test('downloads on mobile data even when automatic is off', () async {
      h
        ..connection = ConnectionKind.mobile
        ..policy = DownloadPolicy.never;
      await h.story('s1');

      await h.library.ensure('s1');
      await h.run();

      expect(h.downloader.ids, ['s1']);
    });

    test('AC-0: the member own recording is never downloaded back', () async {
      await h.story('mine');
      await own('mine');

      await h.library.ensure('mine');
      await h.library.afterSync();
      await h.run();

      expect(h.downloader.started, isEmpty);
    });

    test('AC-0: a story still being sent is not downloaded', () async {
      await h.story('s1');
      await h.store.database
          .into(h.store.database.transfers)
          .insert(
            TransfersCompanion.insert(
              storyId: 's1',
              draftId: 'd1',
              spaceId: 'sp',
              story: '{}',
              stage: 'ready',
              createdAt: 1,
              updatedAt: 1,
            ),
          );

      await h.library.ensure('s1');
      await h.library.afterSync();
      await h.run();

      expect(h.downloader.started, isEmpty);
    });

    test('a file of the wrong size is dropped and fetched again', () async {
      await h.story('s1');

      await play('s1', bytes: 99);
      final left = h.files();
      await h.library.afterSync();
      await h.run();

      expect(left, isEmpty);
      expect(await h.cache.entry('s1'), isNull);
      expect(h.downloader.ids, ['s1', 's1']);
    });

    test('a failed download leaves nothing and is tried again', () async {
      await h.story('s1');
      await h.library.ensure('s1');
      await h.run();

      h.downloader.fail('s1');
      await h.run();
      await h.library.afterSync();
      await h.run();

      expect(await h.cache.entry('s1'), isNull);
      expect(h.downloader.ids, ['s1', 's1']);
    });

    test('a size that cannot be asked keeps the file for later', () async {
      h.size = null;
      await h.story('s1');
      await play('s1');
      expect(h.files(), ['s1.part']);

      h.size = 100;
      await h.library.afterSync();
      await h.run();

      expect(h.files(), ['s1.m4a']);
    });

    test('a download that ended while the app was closed is kept', () async {
      await h.story('s1');
      await h.library.ensure('s1');
      await h.run();
      await h.restart();
      File(
        h.cache.absolute('audio/s1.part'),
      ).writeAsBytesSync(List.filled(100, 1));
      h.downloader.running.clear();

      await h.library.afterSync();
      await h.run();

      expect(h.files(), ['s1.m4a']);
    });
  });

  group('automatic downloads (AC-0c)', () {
    test(
      'new stories download on Wi-Fi, newest first, two at a time',
      () async {
        for (var i = 1; i <= 4; i++) {
          await h.story('s$i', n: i);
        }

        await h.library.afterSync();
        await h.run();
        final first = List.of(h.downloader.ids);
        h.downloader.complete('s4');
        await h.run();

        // The two newest get the two places and start together; which of them
        // has its link first is chance.
        expect(first, unorderedEquals(['s4', 's3']));
        expect(h.downloader.ids, hasLength(3));
        expect(h.downloader.ids.last, 's2');
        expect(h.downloader.maxRunning, 2);
        expect(h.downloader.started.every((d) => d.wifiOnly), isTrue);
      },
    );

    test('nothing on mobile data unless the setting allows it', () async {
      h.connection = ConnectionKind.mobile;
      await h.story('s1');

      await h.library.afterSync();
      await h.run();
      final wifiOnly = h.downloader.started.length;
      h.policy = DownloadPolicy.wifiAndMobile;
      await h.library.settingsChanged();
      await h.run();

      expect(wifiOnly, 0);
      expect(h.downloader.started.single.wifiOnly, isFalse);
    });

    test('nothing when set to never, and running ones stop', () async {
      await h.story('s1');
      await h.library.afterSync();
      await h.run();

      h.policy = DownloadPolicy.never;
      await h.library.settingsChanged();
      await h.run();

      expect(h.downloader.cancelled, ['s1']);
      expect(h.downloader.running, isEmpty);
    });

    test('does not fill the phone past the limit', () async {
      h.limit = 1000;
      await h.story('s1'); // estimated 54 kB

      await h.library.afterSync();
      await h.run();

      expect(h.downloader.started, isEmpty);
    });

    test('playing goes ahead of an automatic download', () async {
      for (var i = 1; i <= 3; i++) {
        await h.story('s$i', n: i);
      }
      await h.library.afterSync();
      await h.run();

      await h.library.ensure('s1');
      await h.run();

      expect(h.downloader.running.keys, contains('s1'));
      expect(h.downloader.running, hasLength(2));
      expect(h.downloader.running['s1']!.wifiOnly, isFalse);
    });

    test('playing a story that waits for Wi-Fi starts it again', () async {
      await h.story('s1');
      await h.library.afterSync();
      await h.run();

      await h.library.ensure('s1');
      await h.run();

      expect(h.downloader.cancelled, ['s1']);
      expect([for (final d in h.downloader.started) d.wifiOnly], [true, false]);
    });
  });

  group('access loss', () {
    test('AC-4: the sync that removes a story deletes its file', () async {
      await h.story('s1');
      await play('s1');

      await h.revoke('s1');
      await h.run();

      expect(h.files(), isEmpty);
      expect(await h.cache.entry('s1'), isNull);
    });

    test('a revoked story stops downloading', () async {
      await h.story('s1');
      await h.library.ensure('s1');
      await h.run();

      await h.revoke('s1');
      await h.run();

      expect(h.downloader.running, isEmpty);
      expect(h.downloader.cancelled, contains('s1'));
    });

    test('a download that ends after the removal leaves no file', () async {
      await h.story('s1');
      await h.library.ensure('s1');
      await h.run();
      await h.revoke('s1');

      h.downloader.complete('s1');
      await h.run();

      expect(h.files(), isEmpty);
      expect(await h.cache.entry('s1'), isNull);
    });

    test('sign-out cancels everything and deletes every file', () async {
      await h.story('s1');
      await h.story('s2');
      await play('s1');
      await h.library.ensure('s2');
      await h.run();

      await h.store.wipe();
      h.downloader.complete('s2');
      await h.run();

      expect(h.downloader.cancelledAll, 1);
      expect(
        await h.store.database.select(h.store.database.audioFiles).get(),
        isEmpty,
      );
      // A file the system wrote after the wipe goes at the next sync.
      await h.library.afterSync();
      await h.run();
      expect(h.files(), isEmpty);
    });
  });

  group('keeping and removing', () {
    test('AC-2: own recordings are never evicted', () async {
      await own('mine');
      await h.story('mine');
      h.limit = 0;

      await h.library.evict();

      expect(h.files(), ['mine.m4a']);
    });

    test('AC-3: the least recently played goes first', () async {
      h.limit = 250;
      for (final id in ['a', 'b', 'c']) {
        await h.story(id);
      }
      await play('a');
      h.clock.advance(const Duration(minutes: 1));
      await play('b');
      h.clock.advance(const Duration(minutes: 1));
      await h.cache.touch('a');

      await play('c');

      expect(h.files(), ['a.m4a', 'c.m4a']);
      expect(h.events.map((e) => e.$1), contains('audio_cache_evicted'));
    });

    test('a pinned story stays when the limit is passed', () async {
      await h.story('a');
      await play('a');
      await h.library.pin(PinScope.story, 'a');
      h.limit = 0;

      await h.library.evict();
      await h.run();

      expect(h.files(), ['a.m4a']);
      expect(h.library.shelf.value.value!.protectedOver(0), isTrue);
    });

    test('keeping a person keeps their stories, also new ones', () async {
      h
        ..limit = 0
        ..connection = ConnectionKind.wifi;
      await h.story('a', narrator: 'sitto');
      await h.story('b', narrator: 'someone');

      await h.library.pin(PinScope.person, 'sitto');
      await h.run();
      await h.story('c', narrator: 'sitto', n: 2);
      await h.library.afterSync();
      await h.run();

      expect(h.downloader.ids.toSet(), {'a', 'c'});
      expect(h.events.where((e) => e.$1 == 'audio_pinned').single.$2, {
        'scope': 'person',
      });
    });

    test('keep everything covers every story', () async {
      await h.story('a');

      await h.library.pin(PinScope.all);
      await h.run();

      expect(await h.library.isKept(await _story(h, 'a')), isTrue);
      expect(h.downloader.ids, ['a']);
    });

    test('remove downloaded keeps own and kept ones, for good', () async {
      for (final id in ['a', 'b']) {
        await h.story(id);
      }
      await own('mine');
      await h.story('mine');
      await play('a');
      await play('b');
      await h.library.pin(PinScope.story, 'b');
      await h.run();

      await h.library.removeDownloaded();
      await h.library.afterSync();
      await h.run();

      expect(h.files(), ['b.m4a', 'mine.m4a']);
      expect(h.downloader.ids, ['a', 'b']);
    });

    test('playing a removed story fetches it again', () async {
      await h.story('a');
      await play('a');
      await h.library.removeFromPhone('a');

      await play('a');

      expect(h.files(), ['a.m4a']);
    });

    test('remove from phone unpins and deletes', () async {
      await h.story('a');
      await play('a');
      await h.library.pin(PinScope.story, 'a');

      await h.library.removeFromPhone('a');
      await h.library.afterSync();
      await h.run();

      expect(h.files(), isEmpty);
      expect(h.downloader.ids, ['a']);
    });

    test('the shelf counts own, kept and downloaded apart', () async {
      await own('mine');
      for (final id in ['mine', 'a', 'b']) {
        await h.story(id);
      }
      await play('a');
      await play('b');
      await h.library.pin(PinScope.story, 'b');
      await h.run();

      final shelf = h.library.shelf.value.value!;

      expect(
        (shelf.ownBytes, shelf.keptBytes, shelf.downloadedBytes),
        (100, 100, 100),
      );
      expect(shelf.onPhone, {'mine', 'a', 'b'});
    });
  });
}

Future<Story> _story(LibraryHarness h, String id) async =>
    Story.fromJson((await h.store.row(RowKind.story, id))!);
