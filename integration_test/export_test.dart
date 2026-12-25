import 'dart:io';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/app_shell.dart';
import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/bootstrap.dart';
import 'package:family_stories/core/network/connectivity.dart';
import 'package:family_stories/features/export/data/audio_fetcher.dart';
import 'package:family_stories/features/export/data/export_cancel.dart';
import 'package:family_stories/features/export/data/export_flag.dart';
import 'package:family_stories/features/export/presentation/export_page.dart';
import 'package:family_stories/features/export/presentation/export_providers.dart';
import 'package:family_stories/features/memories/data/memories_flag.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/demo_story_repository.dart';
import 'package:family_stories/features/stories/presentation/home/home_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'helpers/demo.dart';

/// Demo mode has no audio files: this stands in for the download.
class _SampleFetcher implements AudioFetcher {
  @override
  Future<bool> fetch(String url, File target, ExportCancel cancel) async {
    target.writeAsBytesSync(List.generate(4096, (i) => i % 256));
    return true;
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Spec 18, in demo mode: Settings, Download our stories, Start, share.
  testWidgets('download our stories as one file', (tester) async {
    await restoringErrorHandlers(() async {
      final shared = <String>[];
      await bootstrap(
        () => ProviderScope(
          overrides: [
            homeV2EnabledProvider.overrideWith((ref) async => true),
            memoriesEnabledProvider.overrideWith((ref) async => false),
            exportArchiveEnabledProvider.overrideWith((ref) async => true),
            remoteStoryRepositoryProvider.overrideWithValue(
              DemoStoryRepository(),
            ),
            connectionCheckProvider.overrideWithValue(
              () async => ConnectionKind.wifi,
            ),
            audioFetcherProvider.overrideWithValue(_SampleFetcher()),
            // The system sheet can't be driven from a test.
            shareArchiveProvider.overrideWithValue(
              (path, origin) async => shared.add(path),
            ),
          ],
          child: Consumer(
            builder: (context, ref, _) =>
                AppShell(settings: ref.watch(settingsControllerProvider)),
          ),
        ),
      );
      // Not pumpAndSettle: the record button breathes for ever.
      Future<void> settle() async {
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      Future<void> tap(Finder finder) async {
        await tester.tap(finder);
        await settle();
      }

      await settle();
      for (final key in [
        'onboarding_next',
        'onboarding_skip',
        'consent_deny',
      ]) {
        final button = find.byKey(Key(key));
        if (button.evaluate().isNotEmpty) await tap(button);
      }
      await beat(tester, 1500);

      final l10n = AppLocalizations.of(
        tester.element(find.byType(Scaffold).first),
      );
      await tap(find.bySemanticsLabel(l10n.settingsTitle).first);
      await beat(tester);
      await tap(find.byKey(const Key('settings_export')));
      expect(find.byType(ExportPage), findsOneWidget);
      await beat(tester, 1500);

      await tap(find.byKey(const Key('export_start')));
      // The ZIP is written in real time.
      for (var i = 0; i < 100 && shared.isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await settle();
      expect(shared, hasLength(1));
      expect(File(shared.single).lengthSync(), greaterThan(4096));
      expect(find.text(l10n.exportDoneTitle), findsOneWidget);
      await beat(tester, 2000);
      expect(tester.takeException(), isNull);
    });
  });
}
