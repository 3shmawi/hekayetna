import 'dart:convert';
import 'dart:io';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/transfer_providers.dart';
import 'package:family_stories/core/media/transfer_queue.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/connectivity_provider.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/router/app_redirect.dart';
import 'package:family_stories/core/router/app_router.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/elder/data/elder_mode.dart';
import 'package:family_stories/features/elder/presentation/elder_mode_listener.dart';
import 'package:family_stories/features/prompts/data/prompt_library_loader.dart';
import 'package:family_stories/features/prompts/domain/interview_prompt.dart';
import 'package:family_stories/features/recording/data/memory_draft_store.dart';
import 'package:family_stories/features/settings/data/settings_repository.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/demo_story_repository.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_saver.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'elder.dart';

/// The bundled questions, read at once (the app's loader needs real async).
final PromptLibrary elderPrompts = PromptLibrary.fromJson(
  jsonDecode(File('assets/prompts/prompts.json').readAsStringSync())
      as Map<String, dynamic>,
);

class MockSaver extends Mock implements StorySaver {}

class _Queue extends Mock implements TransferQueue {}

class _Draft extends Fake implements StoryDraft {}

class _Story extends Fake implements Story {}

class _Request extends Fake implements StorySaveRequest {}

/// The real router and elder listener over the demo family, with a recorder,
/// player and saver that need no device.
class ElderApp {
  final drafts = MemoryDraftStore();
  final stories = DemoStoryRepository();
  final engine = ElderEngine();
  final saver = MockSaver();
  final queue = _Queue();
  late final recorder = ElderRecorder(drafts);
  late SharedPreferences prefs;

  /// What the saver or the queue was given.
  StorySaveRequest? saved;
  Story? sent;

  /// How many of the next saves fail.
  int failures = 0;

  /// [person] null starts in the normal app.
  Future<void> setUp({String? person = 'p-sitto'}) async {
    registerFallbackValue(_Draft());
    registerFallbackValue(_Story());
    registerFallbackValue(_Request());
    SharedPreferences.setMockInitialValues({
      'elder_mode_person_id': ?person,
      if (person != null) 'elder_mode_set_by_name': 'Omar',
    });
    prefs = await SharedPreferences.getInstance();
    demoModeSignedInOverride = null;
    ElderMode.active.value = person != null;
    addTearDown(() => ElderMode.active.value = false);
    when(
      () => saver.save(any(), any(), onPhase: any(named: 'onPhase')),
    ).thenAnswer((i) async {
      saved = i.positionalArguments[1] as StorySaveRequest;
      (i.namedArguments[#onPhase] as void Function(SavePhase)?)?.call(
        SavePhase.uploading,
      );
      if (failures-- > 0) return const Failed(NetworkFailure());
      return Success(_Story());
    });
    when(() => queue.send(any(), any())).thenAnswer((i) async {
      if (failures-- > 0) throw const NetworkFailure();
      return sent = i.positionalArguments[1] as Story;
    });
  }

  Future<void> pump(
    WidgetTester tester, {
    String path = '/stories',
    Locale locale = const Locale('en'),
    ThemeData? theme,
    bool fastSend = false,
    bool online = true,
    bool flag = true,
    List<Override> overrides = const [],
  }) async {
    tester.view
      ..physicalSize = const Size(1125, 2436)
      ..devicePixelRatio = 3;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    appRouter.go(path);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          // Tests run as a production build, where the flag is remote.
          elderModeEnabledProvider.overrideWith((ref) async => flag),
          settingsRepositoryProvider.overrideWithValue(
            SettingsRepository(prefs),
          ),
          draftStoreProvider.overrideWithValue(drafts),
          recorderServiceProvider.overrideWithValue(recorder),
          storyRepositoryProvider.overrideWithValue(stories),
          audioEngineProvider.overrideWithValue(engine),
          storySaverProvider.overrideWithValue(saver),
          transferQueueProvider.overrideWithValue(fastSend ? queue : null),
          fastSendProvider.overrideWithValue(fastSend),
          promptLibraryProvider.overrideWith((ref) async => elderPrompts),
          onlineProvider.overrideWith((ref) => Stream.value(online)),
          ...overrides,
        ],
        child: AppUi.testWrap(
          ScreenUtilInit(
            designSize: AppDimens.designSize,
            builder: (context, _) => MaterialApp.router(
              locale: locale,
              theme: theme ?? AppTheme.light,
              routerConfig: appRouter,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) =>
                  ElderModeListener(router: appRouter, child: child!),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }
}
