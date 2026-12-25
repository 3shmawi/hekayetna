@Tags(['golden'])
library;

import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/features/settings/data/app_settings.dart';
import 'package:family_stories/features/settings/presentation/settings_view.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/presentation/mini_player.dart';
import 'package:family_stories/features/stories/presentation/story_search_view.dart';
import 'package:family_stories/features/transcripts/data/models.dart';
import 'package:family_stories/features/transcripts/presentation/transcript_view.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/pump_app.dart';

/// Spec 10: the words of a story (following the player, and waiting), the
/// family's switch and the words in search, in light and dark, English and
/// Arabic. The words are made up.
///
///   flutter test --update-goldens test/golden/transcripts_golden_test.dart
List<TranscriptSegment> _lines(bool ar) => [
  for (final (i, text) in [
    if (ar) ...[
      'كنا ساكنين في شبرا، جنب محطة القطر.',
      'أمي كانت بتعمل أم علي أول ليلة في رمضان.',
      'عمرها ما قاست اللبن، كانت بتسمعه.',
      'Sitto said: listen to the milk.',
    ] else ...[
      'We lived in Shubra then, two streets from the railway.',
      'My mother made Om Ali on the first night of Ramadan.',
      'She never measured the milk. She listened to it.',
      'كانت بتقول: اللبن لما يضحك يبقى خلاص.',
    ],
  ].indexed)
    TranscriptSegment(startMs: i * 12000, endMs: (i + 1) * 12000, text: text),
];

Widget _words(String locale, {required bool waiting}) {
  final ar = locale == 'ar';
  return TranscriptView(
    words: StoryWords(
      status: waiting ? TranscriptStatus.queued : TranscriptStatus.ready,
      segments: waiting ? const [] : _lines(ar),
    ),
    position: const Duration(seconds: 14),
    onReload: () {},
    onLine: (_) {},
    footer: MiniPlayer(
      title: ar ? 'أول أم علي' : 'The first Om Ali',
      isPlaying: true,
      progress: 0.3,
      onToggle: () {},
      onOpen: () {},
    ),
  );
}

Widget _settings() => SettingsView(
  settings: const AppSettings(),
  onLocaleChanged: (_) {},
  onThemeModeChanged: (_) {},
  words: const TranscriptionSettings(
    available: true,
    providerName: 'Sample service',
    enabled: true,
    isOwner: true,
    hasWords: true,
  ),
);

Widget _search(String locale) {
  final ar = locale == 'ar';
  final story = Story(
    id: 'a',
    spaceId: 'sp',
    title: ar ? 'أول أم علي' : 'The first Om Ali',
    visibility: StoryVisibility.family,
    audioPath: 'a',
    durationSeconds: 154,
    createdBy: 'me',
    createdAt: DateTime(2026, 12, 20),
  );
  final query = ar ? 'شبرا' : 'Shubra';
  return StorySearchView(
    controller: TextEditingController(text: query),
    query: query,
    results: const AsyncData([]),
    narratorNames: const {},
    inWords: [
      (
        story,
        WordsHit(storyId: 'a', startMs: 4000, snippet: _lines(ar).first.text),
      ),
    ],
    onChanged: (_) {},
    onClear: () {},
    onOpen: (_) {},
    onPlay: (_) {},
  );
}

Future<void> _shot(
  WidgetTester tester,
  Widget home, {
  required String name,
  required bool dark,
  required String locale,
}) async {
  tester.view
    ..physicalSize = const Size(375, 812) * 2
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppUi.testWrap(
      ProviderScope(
        child: ScreenUtilInit(
          designSize: AppDimens.designSize,
          builder: (context, _) => MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: Locale(locale),
            theme: dark ? AppTheme.dark : AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: home,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (name == 'words_settings') {
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
  }
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/${name}_${dark ? 'dark' : 'light'}_$locale.png'),
  );
}

void main() {
  setUp(loadAppFonts);

  for (final dark in [false, true]) {
    for (final locale in ['en', 'ar']) {
      for (final (name, screen) in [
        ('words', () => _words(locale, waiting: false)),
        ('words_waiting', () => _words(locale, waiting: true)),
        ('words_settings', _settings),
        ('words_search', () => _search(locale)),
      ]) {
        testWidgets('$name ${dark ? 'dark' : 'light'} $locale', (tester) async {
          await _shot(tester, screen(), name: name, dark: dark, locale: locale);
        });
      }
    }
  }
}
