import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/core/media/audio_library.dart';
import 'package:family_stories/core/media/download_plan.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/settings/data/settings_repository.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/settings/presentation/settings_view.dart';
import 'package:family_stories/features/settings/presentation/storage_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_library.dart';
import '../../../helpers/pump_app.dart';

const _shelf = AudioShelf(
  ownBytes: 300000000,
  keptBytes: 100000000,
  downloadedBytes: 12000000,
);

void main() {
  late SettingsRepository settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = SettingsRepository(await SharedPreferences.getInstance());
  });

  Widget page(FakeLibrary library, {bool dark = false, double text = 1}) =>
      ProviderScope(
        overrides: [
          audioLibraryProvider.overrideWithValue(library),
          settingsRepositoryProvider.overrideWithValue(settings),
        ],
        child: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(text)),
            child: Theme(
              data: dark ? AppTheme.dark : Theme.of(context),
              child: const StoragePage(),
            ),
          ),
        ),
      );

  for (final locale in ['en', 'ar']) {
    testWidgets('shows the space used and is accessible ($locale)', (
      tester,
    ) async {
      await tester.pumpApp(page(FakeLibrary(_shelf)), locale: Locale(locale));
      await tester.pumpAndSettle();

      expect(
        find.text(
          locale == 'en'
              ? 'Stories on this phone: 412 MB'
              : 'الحكايات اللي على الموبايل: ٤١٢ ميجا',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('storage_over_limit')), findsNothing);
      await tester.expectAccessible();
    });
  }

  testWidgets('large text does not overflow', (tester) async {
    await tester.pumpApp(page(FakeLibrary(_shelf), text: 2));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('dark mode renders', (tester) async {
    await tester.pumpApp(page(FakeLibrary(_shelf), dark: true));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('says when own and kept stories pass the limit', (tester) async {
    await tester.pumpApp(
      page(FakeLibrary(const AudioShelf(ownBytes: 1200000000))),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('storage_over_limit')), findsOneWidget);
    expect(find.text('Stories on this phone: 1.2 GB'), findsOneWidget);
  });

  testWidgets('limit, keep everything and when to download', (tester) async {
    final library = FakeLibrary(_shelf);
    await tester.pumpApp(page(library));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('storage_limit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings_choice_3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('storage_download')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings_choice_2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('storage_keep_all')));

    expect(settings.load().storageLimit, StorageLimit.gb5);
    expect(settings.load().downloadPolicy, DownloadPolicy.never);
    expect(library.calls, ['pin all']);
  });

  testWidgets('removing downloads asks once', (tester) async {
    final library = FakeLibrary(_shelf);
    await tester.pumpApp(page(library));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('storage_remove')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    final afterCancel = List.of(library.calls);
    await tester.tap(find.byKey(const Key('storage_remove')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('storage_remove_confirm')));
    await tester.pumpAndSettle();

    expect(afterCancel, isEmpty);
    expect(library.calls, ['removeDownloaded']);
  });

  testWidgets('loading, then an error with retry', (tester) async {
    final library = FakeLibrary();
    await tester.pumpApp(withReducedMotion(page(library)));
    await tester.pump();
    expect(find.byType(LoadingView), findsOneWidget);

    library.shelf.value = AsyncValue.error(StateError('db'), StackTrace.empty);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10nEn.retry));

    expect(find.byType(ErrorView), findsOneWidget);
    expect(library.calls, ['refresh']);
  });

  testWidgets('settings has the Storage row only when asked to', (
    tester,
  ) async {
    Widget view(VoidCallback? open) => ProviderScope(
      child: SettingsView(
        settings: settings.load(),
        onLocaleChanged: (_) {},
        onThemeModeChanged: (_) {},
        onOpenStorage: open,
      ),
    );

    await tester.pumpApp(view(null));
    expect(find.byKey(const Key('settings_storage')), findsNothing);
    await tester.pumpApp(view(() {}));
    expect(find.byKey(const Key('settings_storage')), findsOneWidget);
    await tester.expectAccessible();
  });
}
