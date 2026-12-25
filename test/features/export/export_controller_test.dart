import 'dart:async';
import 'dart:io';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/connectivity.dart';
import 'package:family_stories/features/export/data/story_exporter.dart';
import 'package:family_stories/features/export/presentation/export_providers.dart';
import 'package:family_stories/features/family/data/demo_family_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/export_fakes.dart';
import '../../helpers/pump_app.dart';

void main() {
  late ExportHarness harness;
  late ProviderContainer container;
  final shared = <String>[];

  setUp(() {
    shared.clear();
    harness = ExportHarness();
    container = ProviderContainer(
      overrides: [
        familyRepositoryProvider.overrideWithValue(DemoFamilyRepository()),
        storyExporterProvider.overrideWithValue(harness.exporter),
        exportFilesProvider.overrideWithValue(harness.exportFiles),
        connectionCheckProvider.overrideWithValue(() async => harness.kind),
        shareArchiveProvider.overrideWithValue(
          (path, origin) async => shared.add(path),
        ),
      ],
    )..listen(exportControllerProvider, (_, _) {});
  });
  tearDown(() {
    container.dispose();
    harness.dispose();
  });

  ExportController controller() =>
      container.read(exportControllerProvider.notifier);
  ExportState state() => container.read(exportControllerProvider);

  Future<void> untilDownloading() async {
    while (harness.fetcher.fetched.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  test('runs, then shares while the file exists', () async {
    await controller().start(l10nEn);

    final ready = state() as ExportReady;
    expect(ready.missing, 0);
    expect(ready.shared, isFalse);

    await controller().share(null);

    expect(shared, [ready.path]);
    expect((state() as ExportReady).shared, isTrue);

    File(ready.path).deleteSync();
    await controller().share(null);

    expect(shared, hasLength(1));
    expect(state(), isA<ExportIdle>());
  });

  test('one export at a time', () async {
    harness.fetcher.gate = Completer<void>();

    final first = controller().start(l10nEn);
    await untilDownloading();
    await controller().start(l10nEn);
    harness.fetcher.gate!.complete();
    await first;

    expect(harness.fetcher.fetched, hasLength(2));
    expect(state(), isA<ExportReady>());
  });

  test('cancel goes back to the start and deletes the files', () async {
    harness.fetcher.gate = Completer<void>();

    final running = controller().start(l10nEn);
    await untilDownloading();
    await controller().cancel();

    expect(state(), isA<ExportIdle>());
    expect(harness.leftovers, isEmpty);
    await running;
    expect(state(), isA<ExportIdle>());
    expect(harness.leftovers, isEmpty);
  });

  test('a failure and no space are told apart', () async {
    harness.free = 0;
    await controller().start(l10nEn);
    final full = state() as ExportStopped;

    harness
      ..free = null
      ..repository.failure = const NetworkFailure();
    await controller().start(l10nEn);

    expect(full.reason, ExportFailure.noSpace);
    expect(full.neededBytes, greaterThan(0));
    expect((state() as ExportStopped).reason, ExportFailure.offline);
  });

  test('asks about mobile data only when something is missing', () async {
    harness.kind = ConnectionKind.wifi;
    expect(await controller().mobileBytesToAsk(), isNull);

    harness.kind = ConnectionKind.mobile;
    expect(await controller().mobileBytesToAsk(), 2 * 60 * 48000 ~/ 8);

    harness
      ..keepLocally('s1', [1])
      ..keepLocally('s2', [2]);
    expect(await controller().mobileBytesToAsk(), isNull);
  });
}
