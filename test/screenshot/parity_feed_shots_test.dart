@Tags(['golden'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/core/router/app_redirect.dart';
import 'package:family_stories/core/router/app_router.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/prompts/data/prompt_flag.dart';
import 'package:family_stories/features/prompts/data/prompt_library_loader.dart';
import 'package:family_stories/features/prompts/data/saved_prompts_store.dart';
import 'package:family_stories/features/prompts/domain/interview_prompt.dart';
import 'package:family_stories/features/prompts/presentation/prompts_providers.dart';
import 'package:family_stories/features/recording/data/memory_draft_store.dart';
import 'package:family_stories/features/settings/data/settings_repository.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:family_stories/features/stories/presentation/home/home_providers.dart';
import 'package:family_stories/features/stories/presentation/story_feed_page.dart';
import 'package:family_stories/features/stories/presentation/story_page.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'real_font_screens_test.dart' show loadRealFonts;

/// The stories feed inside the real app shell (header, filter chips, the
/// question card, story cards, tab bar) and a pushed story page, with real
/// fonts, on iOS and Android, 390x844 like the Design System artboards.
/// Regenerated on demand and compared by eye with `art/Main.png` and
/// `art/FeedArDark.png`; not compared in CI.
Future<void> _loadCupertinoIcons() async {
  final config =
      jsonDecode(File('.dart_tool/package_config.json').readAsStringSync())
          as Map<String, dynamic>;
  final pkg = (config['packages'] as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((p) => p['name'] == 'cupertino_icons');
  final root = Uri.parse(
    '${File('.dart_tool/package_config.json').absolute.uri.resolve(pkg['rootUri'] as String)}/',
  );
  final font = File.fromUri(root.resolve('assets/CupertinoIcons.ttf'));
  final loader = FontLoader('packages/cupertino_icons/CupertinoIcons')
    ..addFont(Future.value(ByteData.view(font.readAsBytesSync().buffer)));
  await loader.load();
}

Future<void> _pump(
  WidgetTester tester, {
  required TargetPlatform platform,
  required bool dark,
  required String locale,
  required bool pushStory,
}) async {
  final ios = platform == TargetPlatform.iOS;
  final lib = PromptLibrary.fromJson(
    jsonDecode(File(kPromptLibraryAsset).readAsStringSync())
        as Map<String, dynamic>,
  );
  tester.view
    ..physicalSize = const Size(390, 844) * 2
    ..devicePixelRatio = 2
    ..padding = FakeViewPadding(top: ios ? 88 : 48, bottom: ios ? 68 : 0)
    ..viewPadding = FakeViewPadding(top: ios ? 88 : 48, bottom: ios ? 68 : 0);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  appRouter.go('/stories');
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        // The previous Home (`home_v2` off); the new
        // one has its own tests.
        homeV2EnabledProvider.overrideWith((_) async => false),

        draftStoreProvider.overrideWithValue(MemoryDraftStore()),
        settingsRepositoryProvider.overrideWithValue(SettingsRepository(prefs)),
        promptLibraryProvider.overrideWith((_) => lib),
        interviewPromptsEnabledProvider.overrideWith((_) async => true),
        promptsClockProvider.overrideWithValue(() => DateTime(2026, 11, 26)),
        savedPromptsStoreProvider.overrideWith(
          (_) async => SavedPromptsStore(prefs),
        ),
      ],
      child: AppUi.testWrap(
        ScreenUtilInit(
          designSize: AppDimens.designSize,
          builder: (context, _) => MaterialApp.router(
            debugShowCheckedModeBanner: false,
            locale: Locale(locale),
            theme: (dark ? AppTheme.dark : AppTheme.light).copyWith(
              platform: platform,
            ),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: appRouter,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(find.byType(StoryFeedPage), findsOneWidget);
  if (pushStory) {
    final container = ProviderScope.containerOf(
      tester.element(find.byType(StoryFeedPage)),
    );
    final id = container
        .read(storyFeedProvider(const StoryFilter()))
        .value!
        .first
        .id;
    unawaited(appRouter.push('/stories/$id'));
    await tester.pumpAndSettle();
    expect(find.byType(StoryPage), findsOneWidget);
  }
}

void main() {
  setUp(() async {
    await loadRealFonts();
    await _loadCupertinoIcons();
    demoModeSignedInOverride = true;
    Auth.user.value = null;
  });
  tearDown(() {
    demoModeSignedInOverride = null;
    Auth.user.value = null;
    appRouter.go('/');
  });

  for (final c in const [
    (TargetPlatform.iOS, false, 'en', false),
    (TargetPlatform.android, false, 'en', false),
    (TargetPlatform.iOS, true, 'ar', false),
    (TargetPlatform.android, true, 'ar', false),
    (TargetPlatform.iOS, false, 'en', true),
    (TargetPlatform.android, false, 'en', true),
  ]) {
    final (platform, dark, locale, pushed) = c;
    final name =
        'parity_${pushed ? 'story' : 'feed'}_${platform.name}_'
        '${dark ? 'dark' : 'light'}_$locale';
    testWidgets(name, (tester) async {
      await _pump(
        tester,
        platform: platform,
        dark: dark,
        locale: locale,
        pushStory: pushed,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('shots/$name.png'),
      );
    });
  }
}
