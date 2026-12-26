import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/settings/data/settings_repository.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/settings/presentation/settings_page.dart';
import 'package:family_stories/features/stories/data/share_search_flag.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/story_page.dart';
import 'package:family_stories/features/stories/presentation/story_search_page.dart';
import 'package:family_stories/features/transcripts/data/demo_transcript_repository.dart';
import 'package:family_stories/features/transcripts/data/models.dart';
import 'package:family_stories/features/transcripts/data/transcripts_flag.dart';
import 'package:family_stories/features/transcripts/presentation/transcript_page.dart';
import 'package:family_stories/features/transcripts/presentation/transcript_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/elder.dart' show ElderEngine;
import '../../../helpers/pump_app.dart';

/// Words whose answers the test chooses.
class _Words extends DemoTranscriptRepository {
  TranscriptionSettings? config;
  bool searchFails = false;

  @override
  Future<Result<TranscriptionSettings?>> settings(String spaceId) async =>
      config != null ? Success(config) : await super.settings(spaceId);

  @override
  Future<Result<List<WordsHit>>> search(String query, String spaceId) async =>
      searchFails
      ? const Failed(NetworkFailure())
      : await super.search(query, spaceId);
}

void main() {
  late _Words words;
  late SettingsRepository settings;

  setUp(() async {
    words = _Words();
    SharedPreferences.setMockInitialValues({});
    settings = SettingsRepository(await SharedPreferences.getInstance());
  });

  Future<void> pumpAt(
    WidgetTester t,
    String location, {
    bool flag = true,
  }) async {
    t.view
      ..physicalSize = const Size(1125, 2436)
      ..devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(path: '/settings', builder: (_, _) => const SettingsPage()),
        GoRoute(path: '/search', builder: (_, _) => const StorySearchPage()),
        GoRoute(
          path: '/stories/:id',
          builder: (_, s) => StoryPage(storyId: s.pathParameters['id']!),
          routes: [
            GoRoute(
              path: 'words',
              builder: (_, s) =>
                  TranscriptPage(storyId: s.pathParameters['id']!),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          transcriptsEnabledProvider.overrideWith((_) async => flag),
          transcriptRepositoryProvider.overrideWithValue(words),
          shareAndSearchEnabledProvider.overrideWith((_) async => false),
          settingsRepositoryProvider.overrideWithValue(settings),
          audioEngineProvider.overrideWithValue(ElderEngine()),
        ],
        child: AppUi.testWrap(
          ScreenUtilInit(
            designSize: AppDimens.designSize,
            builder: (context, _) => MaterialApp.router(
              theme: AppTheme.light,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              routerConfig: router,
              builder: (context, child) => withReducedMotion(child!),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Duration playerAt(WidgetTester t) => ProviderScope.containerOf(
    t.element(find.byType(MaterialApp)),
  ).read(audioPlayerControllerProvider).position;

  /// The sheet may need scrolling to reach its buttons.
  Future<void> tapInSheet(WidgetTester t, Finder button) async {
    await t.ensureVisible(button);
    await t.pumpAndSettle();
    await t.tap(button);
    await t.pumpAndSettle();
  }

  Future<void> menu(WidgetTester t, String label) async {
    await t.tap(find.byTooltip(l10nEn.storyMore));
    await t.pumpAndSettle();
    await t.tap(find.text(label));
    await t.pumpAndSettle();
  }

  testWidgets('the story page opens the words, and a line plays from there', (
    t,
  ) async {
    await pumpAt(t, AppRoutes.storyDetail('s-om-ali'));
    await t.ensureVisible(find.byKey(const Key('story_words')));
    await t.tap(find.byKey(const Key('story_words')));
    await t.pumpAndSettle();
    expect(find.byType(TranscriptPage), findsOneWidget);

    await t.tap(find.text(DemoTranscriptRepository.sampleSegments[2].text));
    await t.pumpAndSettle();

    expect(playerAt(t), const Duration(seconds: 21));
    // The mini player is at the bottom.
    expect(find.byTooltip(l10nEn.storyPause), findsOneWidget);
    await t.expectAccessible();
  });

  testWidgets('no words and nothing on the way: no button', (t) async {
    await words.setOptOut('s-om-ali', optOut: true);
    await pumpAt(t, AppRoutes.storyDetail('s-om-ali'));
    expect(find.byKey(const Key('story_words')), findsNothing);
  });

  testWidgets('flag off: no button, no menu entry, no settings, no hits', (
    t,
  ) async {
    await pumpAt(t, AppRoutes.storyDetail('s-om-ali'), flag: false);
    expect(find.byKey(const Key('story_words')), findsNothing);
    await t.tap(find.byTooltip(l10nEn.storyMore));
    await t.pumpAndSettle();
    expect(find.text(l10nEn.transcriptMenuLeaveOut), findsNothing);

    await pumpAt(t, '/settings', flag: false);
    expect(find.byKey(const Key('settings_words')), findsNothing);
  });

  testWidgets('the recorder leaves a story out, and lets it back in', (
    t,
  ) async {
    await pumpAt(t, AppRoutes.storyDetail('s-om-ali'));
    await menu(t, l10nEn.transcriptMenuLeaveOut);
    expect(find.text(l10nEn.transcriptLeaveOutBody), findsOneWidget);
    await tapInSheet(t, find.byKey(const Key('words_confirm')));
    expect(find.byKey(const Key('story_words')), findsNothing);

    await menu(t, l10nEn.transcriptMenuInclude);
    expect(find.byKey(const Key('story_words')), findsOneWidget);
  });

  testWidgets('settings ask for consent before turning words on', (t) async {
    await words.setEnabled('demo-space', enabled: false);
    await pumpAt(t, '/settings');
    final row = find.byKey(const Key('settings_words'));
    await t.scrollUntilVisible(row, 200);
    const service = 'Sample service (demo)';
    expect(
      find.text(l10nEn.transcriptSettingsSubtitle(service)),
      findsOneWidget,
    );

    await t.tap(row);
    await t.pumpAndSettle();
    expect(find.text(l10nEn.transcriptConsentBody(service)), findsOneWidget);
    await tapInSheet(t, find.text(l10nEn.cancel));
    expect(await _enabled(words), isFalse);

    await t.tap(row);
    await t.pumpAndSettle();
    await tapInSheet(t, find.byKey(const Key('words_confirm')));
    expect(await _enabled(words), isTrue);
    await t.expectAccessible();

    await t.scrollUntilVisible(
      find.byKey(const Key('settings_words_delete')),
      200,
    );
    await t.tap(find.byKey(const Key('settings_words_delete')));
    await t.pumpAndSettle();
    await tapInSheet(t, find.byKey(const Key('words_confirm')));
    expect(find.byKey(const Key('settings_words_delete')), findsNothing);
  });

  testWidgets('no service configured: nothing about words in settings', (
    t,
  ) async {
    words.config = const TranscriptionSettings(isOwner: true);
    await pumpAt(t, '/settings');
    await t.drag(find.byType(ListView), const Offset(0, -2000));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('settings_words')), findsNothing);
    expect(find.text(l10nEn.transcriptTitle), findsNothing);
  });

  testWidgets('only the family owner sees the switch', (t) async {
    words.config = const TranscriptionSettings(
      available: true,
      providerName: 'X',
    );
    await pumpAt(t, '/settings');
    await t.drag(find.byType(ListView), const Offset(0, -2000));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('settings_words')), findsNothing);
  });

  Future<void> type(WidgetTester t, String text) async {
    await t.enterText(find.byKey(const Key('search_field')), text);
    await t.pump(kSearchDebounce + const Duration(milliseconds: 50));
    await t.pumpAndSettle();
  }

  testWidgets('search finds words and opens the story at that time', (t) async {
    await pumpAt(t, '/search');
    await type(t, 'measured');
    expect(find.byKey(const Key('search_words_s-om-ali')), findsOneWidget);
    expect(find.text(l10nEn.searchNoResultsTitle), findsNothing);
    await t.expectAccessible();
    await t.tap(find.byKey(const Key('search_words_s-om-ali')));
    await t.pumpAndSettle();

    expect(find.byType(StoryPage), findsOneWidget);
    expect(playerAt(t), const Duration(seconds: 21));
  });

  testWidgets('a failing word search leaves the search on the phone', (
    t,
  ) async {
    words.searchFails = true;
    await pumpAt(t, '/search');
    await type(t, 'Om Ali');

    expect(find.text('The first Om Ali (sample)'), findsOneWidget);
    expect(find.byKey(const Key('search_words_s-om-ali')), findsNothing);
  });

  testWidgets('words turned off: no hits', (t) async {
    await words.setEnabled('demo-space', enabled: false);
    await pumpAt(t, '/search');
    await type(t, 'measured');
    expect(find.text(l10nEn.searchNoResultsTitle), findsOneWidget);
  });
}

Future<bool> _enabled(DemoTranscriptRepository words) async =>
    ((await words.settings('demo-space')) as Success<TranscriptionSettings?>)
        .value!
        .enabled;
