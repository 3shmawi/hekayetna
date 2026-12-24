import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/router/app_router.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/elder/data/elder_mode.dart';
import 'package:family_stories/features/memories/data/memories_flag.dart';
import 'package:family_stories/features/memories/presentation/memories_providers.dart';
import 'package:family_stories/features/memories/presentation/reminders_listener.dart';
import 'package:family_stories/features/prompts/data/prompt_library_loader.dart';
import 'package:family_stories/features/recording/data/memory_draft_store.dart';
import 'package:family_stories/features/settings/data/settings_repository.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/last_visit_store.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'elder.dart';
import 'elder_app.dart' show elderPrompts;
import 'fake_notifications.dart';

/// Who is signed in, so a test can sign out.
final testUserProvider = NotifierProvider<TestUser, String?>(TestUser.new);

class TestUser extends Notifier<String?> {
  @override
  String? build() => 'demo-user';

  // A setter-style method is the Notifier convention.
  // ignore: use_setters_to_change_properties
  void set(String? id) => state = id;
}

/// The real router and reminders listener over the demo family, a year to the
/// day after the demo story was recorded (20 November 2027).
class MemoriesApp {
  final device = FakeNotifications();
  final engine = ElderEngine();
  late SharedPreferences prefs;
  late SettingsRepository settings;
  late ProviderContainer container;

  Future<void> setUp({Map<String, Object> values = const {}}) async {
    SharedPreferences.setMockInitialValues({'review.launches': 2, ...values});
    prefs = await SharedPreferences.getInstance();
    settings = SettingsRepository(prefs);
  }

  Future<void> pump(
    WidgetTester tester, {
    bool flag = true,
    Locale locale = const Locale('en'),
    String path = '/stories',
  }) async {
    tester.view
      ..physicalSize = const Size(1125, 2436)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    appRouter.go(path);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          draftStoreProvider.overrideWithValue(MemoryDraftStore()),
          settingsRepositoryProvider.overrideWithValue(settings),
          audioEngineProvider.overrideWithValue(engine),
          memoriesEnabledProvider.overrideWith((ref) async => flag),
          notificationsProvider.overrideWithValue(device),
          elderModeEnabledProvider.overrideWith((ref) async => true),
          promptLibraryProvider.overrideWith((ref) => elderPrompts),
          currentUserIdProvider.overrideWith(
            (ref) => ref.watch(testUserProvider),
          ),
          homeV2EnabledProvider.overrideWith((ref) async => true),
          lastVisitStoreProvider.overrideWith((ref) => LastVisitStore(prefs)),
          homeClockProvider.overrideWithValue(() => DateTime(2027, 11, 20, 8)),
        ],
        child: AppUi.testWrap(
          ScreenUtilInit(
            designSize: AppDimens.designSize,
            builder: (context, _) => MaterialApp.router(
              locale: locale,
              theme: AppTheme.light,
              routerConfig: appRouter,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) => RemindersListener(
                router: appRouter,
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    container = ProviderScope.containerOf(
      tester.element(find.byType(RemindersListener)),
    );
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
  }
}
