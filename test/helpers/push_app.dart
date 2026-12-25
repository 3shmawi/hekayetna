import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/router/app_router.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/features/elder/data/elder_mode.dart';
import 'package:family_stories/features/memories/data/memories_flag.dart';
import 'package:family_stories/features/memories/presentation/memories_providers.dart';
import 'package:family_stories/features/memories/presentation/reminders_listener.dart';
import 'package:family_stories/features/push/data/push_flag.dart';
import 'package:family_stories/features/push/presentation/push_listener.dart';
import 'package:family_stories/features/push/presentation/push_providers.dart';
import 'package:family_stories/features/recording/data/memory_draft_store.dart';
import 'package:family_stories/features/settings/data/settings_repository.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/demo_story_repository.dart';
import 'package:family_stories/features/stories/data/last_visit_store.dart';
import 'package:family_stories/features/stories/data/models.dart';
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
import 'fake_notifications.dart';
import 'fake_push.dart';
import 'memories_app.dart' show TestUser, testUserProvider;

/// A story the server has, under a real-looking id.
const kPushedStory = '0f8b2c9a-1111-4222-8333-abcdefabcdef';

/// The demo stories plus [kPushedStory].
class PushStories extends DemoStoryRepository {
  @override
  Future<Result<Story?>> getStory(String storyId) async =>
      storyId == kPushedStory
      ? Success(
          Story(
            id: kPushedStory,
            spaceId: 'demo-space',
            title: 'The pushed story',
            visibility: StoryVisibility.family,
            audioPath: 'demo/pushed.m4a',
            durationSeconds: 60,
            createdBy: 'demo-user',
            createdAt: DateTime(2026, 12, 20),
            narratorIds: const ['p-sitto'],
          ),
        )
      : await super.getStory(storyId);
}

/// The real router with the push and reminders listeners, over the demo
/// family.
class PushApp {
  final client = FakePushClient();
  final server = FakePushTokens();
  final device = FakeNotifications(allowed: true);
  late SharedPreferences prefs;
  late SettingsRepository settings;
  late ProviderContainer container;

  Future<void> setUp({Map<String, Object> values = const {}}) async {
    SharedPreferences.setMockInitialValues({'review.launches': 2, ...values});
    prefs = await SharedPreferences.getInstance();
    settings = SettingsRepository(prefs);
    addTearDown(() => Auth.releaseDevice = null);
  }

  Future<void> pump(
    WidgetTester tester, {
    bool flag = true,
    bool memories = false,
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
          audioEngineProvider.overrideWithValue(ElderEngine()),
          memoriesEnabledProvider.overrideWith((ref) async => memories),
          notificationsProvider.overrideWithValue(device),
          elderModeEnabledProvider.overrideWith((ref) async => true),
          currentUserIdProvider.overrideWith(
            (ref) => ref.watch(testUserProvider),
          ),
          homeV2EnabledProvider.overrideWith((ref) async => true),
          lastVisitStoreProvider.overrideWith((ref) => LastVisitStore(prefs)),
          homeClockProvider.overrideWithValue(() => DateTime(2026, 12, 25, 12)),
          syncEngineProvider.overrideWithValue(null),
          remoteStoryRepositoryProvider.overrideWithValue(PushStories()),
          pushClientProvider.overrideWithValue(client),
          pushTokensRemoteProvider.overrideWithValue(server),
          pushEnabledProvider.overrideWith((ref) async => flag),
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
              builder: (context, child) => PushListener(
                router: appRouter,
                child: RemindersListener(
                  router: appRouter,
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    container = ProviderScope.containerOf(
      tester.element(find.byType(PushListener)),
    );
  }

  TestUser get user => container.read(testUserProvider.notifier);

  String get path => appRouter.routerDelegate.currentConfiguration.uri.path;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
  }
}
