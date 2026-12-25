import 'dart:io';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/connectivity.dart';
import 'package:family_stories/core/network/connectivity_provider.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/features/export/data/export_cancel.dart';
import 'package:family_stories/features/export/data/export_files.dart';
import 'package:family_stories/features/export/data/export_flag.dart';
import 'package:family_stories/features/export/data/story_exporter.dart';
import 'package:family_stories/features/export/presentation/export_housekeeping.dart';
import 'package:family_stories/features/export/presentation/export_page.dart';
import 'package:family_stories/features/export/presentation/export_providers.dart';
import 'package:family_stories/features/export/presentation/export_view.dart';
import 'package:family_stories/features/family/data/demo_family_repository.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/settings/data/app_settings.dart';
import 'package:family_stories/features/settings/presentation/settings_view.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/export_fakes.dart';
import '../../helpers/pump_app.dart';

final _plan = ExportPlan(
  stories: [exportStory('s1'), exportStory('s2')],
  totalBytes: 3 * 1000 * 1000,
  missingBytes: 2 * 1000 * 1000,
);

class _Exporter extends Fake implements StoryExporter {
  ExportPlan next = _plan;
  final runs = <bool>[];
  ExportResult result = const ExportSucceeded(
    path: '/nowhere.zip',
    total: 2,
    missing: 0,
  );

  @override
  Future<ExportPlan> plan(String spaceId) async => next;

  @override
  Future<ExportResult> run(
    FamilySpace space, {
    required AppLocalizations l10n,
    required ExportCancel cancel,
    required ExportProgress onProgress,
    bool allowMobile = false,
  }) async {
    runs.add(allowMobile);
    onProgress(1, 2);
    return result;
  }
}

class _User extends Notifier<String?> {
  @override
  String? build() => 'demo-user';

  // A setter-style method is the Notifier convention.
  // ignore: use_setters_to_change_properties
  void set(String? id) => state = id;
}

final _user = NotifierProvider<_User, String?>(_User.new);

Widget _view(
  ExportState state, {
  AsyncValue<ExportPlan>? plan,
  bool offline = false,
}) => ExportView(
  plan: plan ?? AsyncData(_plan),
  state: state,
  offline: offline,
  onStart: () {},
  onCancel: () {},
  onShare: () {},
  onNew: () {},
  onRetry: () {},
);

const _states = <ExportState>[
  ExportIdle(),
  ExportRunning(done: 1, total: 2),
  ExportRunning(done: 1, total: 2, packing: true),
  ExportReady(path: '/a.zip', total: 2, missing: 0),
  ExportReady(path: '/a.zip', total: 2, missing: 1, shared: true),
  ExportStopped(ExportFailure.noSpace, neededBytes: 5000000),
  ExportStopped(ExportFailure.offline),
];

void main() {
  for (final locale in ['en', 'ar']) {
    for (final dark in [false, true]) {
      testWidgets('every state is accessible ($locale, dark: $dark)', (
        tester,
      ) async {
        for (final state in _states) {
          await tester.pumpApp(
            Builder(
              builder: (context) => Theme(
                data: dark ? AppTheme.dark : AppTheme.light,
                child: _view(state, offline: true),
              ),
            ),
            locale: Locale(locale),
          );
          await tester.expectAccessible();
          expect(tester.takeException(), isNull);
        }
      });
    }

    testWidgets('200 % text does not overflow ($locale)', (tester) async {
      for (final state in _states) {
        await tester.pumpApp(
          Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: _view(state, offline: true),
            ),
          ),
          locale: Locale(locale),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('loading, error with retry, and empty', (tester) async {
    await tester.pumpApp(_view(const ExportIdle(), plan: const AsyncLoading()));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpApp(
      _view(
        const ExportIdle(),
        plan: const AsyncError(NetworkFailure(), StackTrace.empty),
      ),
    );
    await tester.pump();
    expect(find.text(l10nEn.retry), findsOneWidget);

    await tester.pumpApp(
      _view(const ExportIdle(), plan: const AsyncData(ExportPlan(stories: []))),
    );
    await tester.pump();
    expect(find.text(l10nEn.exportEmpty), findsOneWidget);
    expect(find.byKey(const Key('export_start')), findsNothing);
  });

  testWidgets('says what will be included, in Arabic digits too', (
    tester,
  ) async {
    await tester.pumpApp(_view(const ExportIdle()));
    expect(find.text('2 stories · about 3 MB'), findsOneWidget);

    await tester.pumpApp(_view(const ExportIdle()), locale: const Locale('ar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('حكايتين · حوالي ٣'), findsOneWidget);
  });

  group('page', () {
    late _Exporter exporter;
    late List<String> shared;
    late Directory temp;
    var kind = ConnectionKind.wifi;

    setUp(() {
      exporter = _Exporter();
      shared = [];
      temp = Directory.systemTemp.createTempSync('page_test');
      kind = ConnectionKind.wifi;
    });
    tearDown(() => temp.deleteSync(recursive: true));

    Future<void> pump(WidgetTester tester, {bool enabled = true}) async {
      await tester.pumpApp(
        ProviderScope(
          overrides: [
            exportArchiveEnabledProvider.overrideWith((ref) async => enabled),
            familyRepositoryProvider.overrideWithValue(DemoFamilyRepository()),
            storyExporterProvider.overrideWithValue(exporter),
            connectionCheckProvider.overrideWithValue(() async => kind),
            onlineProvider.overrideWith((ref) => Stream.value(true)),
            shareArchiveProvider.overrideWithValue(
              (path, origin) async => shared.add(path),
            ),
          ],
          child: const ExportPage(),
        ),
      );
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 400));
      }
    }

    testWidgets('Start runs it and opens the share sheet', (tester) async {
      final file = File('${temp.path}/a.zip')..createSync();
      exporter.result = ExportSucceeded(path: file.path, total: 2, missing: 0);
      await pump(tester);

      await tester.tap(find.byKey(const Key('export_start')));
      await tester.pumpAndSettle();

      expect(exporter.runs, [false]);
      expect(shared, [file.path]);
      expect(find.text(l10nEn.exportShareAgain), findsOneWidget);
    });

    testWidgets('mobile data: asks first, and No runs nothing', (tester) async {
      kind = ConnectionKind.mobile;
      await pump(tester);

      await tester.tap(find.byKey(const Key('export_start')));
      await tester.pumpAndSettle();
      expect(find.text(l10nEn.exportMobileBody('2 MB')), findsOneWidget);
      await tester.expectAccessible();
      await tester.tap(find.byKey(const Key('export_mobile_cancel')));
      await tester.pumpAndSettle();
      expect(exporter.runs, isEmpty);

      await tester.tap(find.byKey(const Key('export_start')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('export_mobile_confirm')));
      await tester.pumpAndSettle();
      expect(exporter.runs, [true]);
    });

    testWidgets('flag off: nothing of it', (tester) async {
      await pump(tester, enabled: false);

      expect(find.byKey(const Key('export_start')), findsNothing);
      expect(find.text(l10nEn.exportTitle), findsNothing);
    });
  });

  testWidgets('Settings shows the row only when there is one', (tester) async {
    Widget settings(VoidCallback? onExport) => ProviderScope(
      child: SettingsView(
        settings: const AppSettings(),
        onLocaleChanged: (_) {},
        onThemeModeChanged: (_) {},
        onExport: onExport,
      ),
    );

    await tester.pumpApp(settings(null));
    expect(find.byKey(const Key('settings_export')), findsNothing);

    await tester.pumpApp(settings(() {}));
    expect(find.byKey(const Key('settings_export')), findsOneWidget);
  });

  testWidgets('sign-out (and account deletion) removes every export', (
    tester,
  ) async {
    final temp = Directory.systemTemp.createTempSync('signout_test');
    addTearDown(() => temp.deleteSync(recursive: true));
    File make(String path) =>
        File('${temp.path}/$path')..createSync(recursive: true);
    final old = make('exports/before.zip')
      ..setLastModifiedSync(DateTime.now().subtract(const Duration(days: 2)));

    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => ref.watch(_user)),
        exportFilesProvider.overrideWithValue(
          ExportFiles(temporary: () async => temp),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const ExportHousekeeping(child: SizedBox()),
      ),
    );
    await tester.pumpAndSettle();
    // App start: the old one goes.
    expect(old.existsSync(), isFalse);

    final mine = make('exports/mine.zip');
    final copy = make('share_plus/mine.zip');
    container.read(_user.notifier).set(null);
    await tester.pump();
    await tester.pump();

    expect(mine.existsSync(), isFalse);
    expect(copy.existsSync(), isFalse);
  });
}
