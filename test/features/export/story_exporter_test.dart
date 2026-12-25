import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/connectivity.dart';
import 'package:family_stories/features/export/data/export_cancel.dart';
import 'package:family_stories/features/export/data/story_exporter.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/export_fakes.dart';
import '../../helpers/pump_app.dart';

void main() {
  late ExportHarness harness;
  setUp(() => harness = ExportHarness());
  tearDown(() => harness.dispose());

  final progress = <(int, int, bool)>[];
  Future<ExportResult> run({bool allowMobile = false, ExportCancel? cancel}) {
    progress.clear();
    return harness.exporter.run(
      exportSpace,
      l10n: l10nEn,
      cancel: cancel ?? ExportCancel(),
      allowMobile: allowMobile,
      onProgress: (done, total, {packing = false}) =>
          progress.add((done, total, packing)),
    );
  }

  Map<String, List<int>> read(ExportResult result) {
    final path = (result as ExportSucceeded).path;
    final archive = ZipDecoder().decodeBytes(
      File(path).readAsBytesSync(),
      verify: true,
    );
    return {for (final f in archive) f.name: f.content};
  }

  Map<String, dynamic> manifest(Map<String, List<int>> zip) =>
      jsonDecode(utf8.decode(zip['stories.json']!)) as Map<String, dynamic>;

  test('local files and downloads end up in the ZIP, byte for byte', () async {
    final local = sampleBytes(5000, 9);
    harness.keepLocally('s1', local);

    final result = await run();
    final zip = read(result);

    expect((result as ExportSucceeded).missing, 0);
    expect(
      result.path,
      endsWith('/exports/Hekayetna - The Ashmawy family - 2026-12-24.zip'),
    );
    expect(zip.keys, [
      'audio/001 - Story s1.m4a',
      'audio/002 - Story s2.m4a',
      'stories.json',
      'README.txt',
    ]);
    expect(zip['audio/001 - Story s1.m4a'], local);
    expect(zip['audio/002 - Story s2.m4a'], harness.fetcher.files.values.last);
    expect(harness.fetcher.fetched.length, 1);
    expect(progress.last, (2, 2, true));
    expect(harness.leftovers, [result.path.split('/exports/').last]);
    // The library's file is untouched.
    expect(File(harness.local['s1']!).readAsBytesSync(), local);
  });

  test('stories.json says what it should, and nothing secret', () async {
    final result = await run();
    final zip = read(result);

    final json = manifest(zip);
    final story = (json['stories'] as List).first as Map<String, dynamic>;

    expect(json.keys, ['version', 'exported_at', 'family_name', 'stories']);
    expect(json['version'], 1);
    expect(json['family_name'], 'The Ashmawy family');
    expect(story, {
      'title': 'Story s1',
      'narrators': ['Sitto Amina (sample)'],
      'people': story['people'],
      'approximate_date': {'label': 'Summer 1960', 'year': 1960},
      'topic': {
        'key': 'ramadan_eid_traditions',
        'label': (story['topic'] as Map)['label'],
      },
      'visibility': 'Selected people',
      'recorded_at': '2026-11-01T00:00:00.000Z',
      'duration_seconds': 60,
      'recorded_by': story['recorded_by'],
      'description': 'About s1',
      'audio_file': 'audio/001 - Story s1.m4a',
      'missing': false,
    });
    expect(story['people'], hasLength(2));
    final text = utf8.decode([...zip['stories.json']!, ...zip['README.txt']!]);
    for (final secret in [
      'demo-space',
      'demo-user',
      'secret',
      'ABC2345',
      'p-sitto',
      'p-giddu',
      's1/',
      '://',
      '@',
      'token',
    ]) {
      expect(text, isNot(contains(secret)), reason: secret);
    }
  });

  test('a file that cannot be fetched is listed as missing', () async {
    harness.fetcher.files.remove(harness.fetcher.files.keys.last);

    final result = await run();
    final zip = read(result);

    expect((result as ExportSucceeded).missing, 1);
    final second = (manifest(zip)['stories'] as List)[1] as Map;
    expect(second['missing'], isTrue);
    expect(second['audio_file'], isNull);
    expect(utf8.decode(zip['README.txt']!), contains('- Story s2'));
    expect(zip.keys.where((k) => k.startsWith('audio/')), hasLength(1));
  });

  test('a story lost meanwhile keeps its recording out', () async {
    harness.keepLocally('s2', [1, 2, 3]);
    harness.repository.onList = (call) {
      // The third listing is the check before packing.
      if (call == 2) harness.repository.visible.removeLast();
    };

    final result = await run();

    expect((result as ExportSucceeded).missing, 1);
    expect(read(result).keys, isNot(contains('audio/002 - Story s2.m4a')));
  });

  test('only what the repository lists is signed or packed', () async {
    harness.keepLocally('hidden', [1]);

    final result = await run();

    expect(read(result).keys.join(), isNot(contains('hidden')));
    expect(harness.signed, hasLength(2));
  });

  test('mobile data is only used when allowed', () async {
    harness
      ..kind = ConnectionKind.mobile
      ..keepLocally('s1', [1, 2]);

    final refused = await run() as ExportSucceeded;
    expect(refused.missing, 1);
    expect(harness.fetcher.fetched, isEmpty);

    final allowed = await run(allowMobile: true) as ExportSucceeded;
    expect(allowed.missing, 0);
    expect(harness.fetcher.fetched, hasLength(1));
  });

  test('offline with nothing on the phone fails, leaving no file', () async {
    harness.kind = ConnectionKind.none;

    final result = await run();

    expect((result as ExportFailed).reason, ExportFailure.offline);
    expect(harness.leftovers, isEmpty);
  });

  test('too little space stops before anything is downloaded', () async {
    harness.free = 1000;

    final result = await run();

    expect((result as ExportFailed).reason, ExportFailure.noSpace);
    expect(result.neededBytes, greaterThan(0));
    expect(harness.signed, isEmpty);
    expect(harness.leftovers, isEmpty);
  });

  test('the space needed counts downloads and two copies', () async {
    harness.keepLocally('s1', List.filled(1000, 0));

    final plan = await harness.exporter.plan(exportSpace.id);

    expect(plan.missingBytes, 60 * 48000 ~/ 8);
    expect(plan.totalBytes, plan.missingBytes + 1000);
    expect(
      plan.requiredBytes,
      plan.missingBytes + 2 * plan.totalBytes + 10 * 1000 * 1000,
    );
  });

  test('cancel stops the download and deletes partial files', () async {
    harness.fetcher.gate = Completer<void>();
    final cancel = ExportCancel();

    final running = run(cancel: cancel);
    while (harness.fetcher.fetched.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    cancel.cancel();

    await expectLater(running, throwsA(isA<ExportCancelled>()));
    expect(harness.leftovers, isEmpty);
  });

  test('a failure while listing is passed on, leaving no file', () async {
    harness.repository.failure = const NetworkFailure();

    await expectLater(run(), throwsA(isA<NetworkFailure>()));
    expect(harness.leftovers, isEmpty);
  });

  test('a new export removes the one before and stray partials', () async {
    final old = File('${harness.temp.path}/exports/old.zip')
      ..createSync(recursive: true);
    final shared = File('${harness.temp.path}/share_plus/old.zip')
      ..createSync(recursive: true);

    await run();

    expect(old.existsSync(), isFalse);
    expect(shared.existsSync(), isFalse);
  });
}
