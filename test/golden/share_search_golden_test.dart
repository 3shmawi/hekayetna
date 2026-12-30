@Tags(['golden'])
library;

import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_view.dart';
import 'package:family_stories/features/stories/presentation/share_suggestion_card.dart';
import 'package:family_stories/features/stories/presentation/story_search_view.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/pump_app.dart';
import '../helpers/search_card.dart';

/// Spec 16: the audience icons and the "joined, share?" card on Home, grouped
/// search and recent searches, in light and dark, English and Arabic.
///
///   flutter test --update-goldens test/golden/share_search_golden_test.dart
Story _story(String id, String title, StoryVisibility visibility) => Story(
  id: id,
  spaceId: 'sp',
  title: title,
  visibility: visibility,
  audioPath: 'a/$id',
  durationSeconds: 724,
  createdBy: 'me',
  createdAt: DateTime(2026, 12, 20),
  narratorIds: const ['fatma'],
);

List<Story> _stories(bool ar) => [
  _story('a', ar ? 'أول أم علي' : 'The first Om Ali', StoryVisibility.private),
  _story('b', ar ? 'ليالي رمضان' : 'Ramadan nights', StoryVisibility.selected),
  _story('c', ar ? 'بيتنا القديم' : 'Our old house', StoryVisibility.family),
];

Widget _home(String locale) {
  final ar = locale == 'ar';
  return HomeView(
    stories: AsyncData(_stories(ar)),
    now: DateTime(2026, 12, 21, 12),
    lastVisit: null,
    selectedNarratorId: null,
    personNames: {'fatma': ar ? 'ستو فاطمة' : 'Sitto Fatma'},
    familyName: ar ? 'عيلة العشماوي' : 'The Ashmawy family',
    isSoloFamily: false,
    currentUserId: 'me',
    player: const PlayerState(),
    showAudience: true,
    anniversarySlot: ShareSuggestionCard(
      name: ar ? 'نور' : 'Nour',
      title: ar ? 'أول أم علي' : 'The first Om Ali',
      gender: PersonGender.female,
      onShare: () {},
      onDismiss: () {},
    ),
    onInvite: () {},
    onSearch: () {},
    onPerson: (_) {},
    onPlay: (_) {},
    onOpen: (_) {},
    onMenuAction: (_, _) {},
    onRefresh: () async {},
    onSeeQuestions: () {},
  );
}

Widget _search(String locale, {required bool recent}) {
  final ar = locale == 'ar';
  return StorySearchView(
    controller: TextEditingController(text: recent ? '' : (ar ? 'ستو' : 'om')),
    query: recent ? '' : (ar ? 'ستو' : 'om'),
    results: AsyncData(recent ? const [] : [_stories(ar).first]),
    storyCard: searchCard(names: {'fatma': ar ? 'ستو فاطمة' : 'Sitto Fatma'}),
    grouped: true,
    people: recent
        ? const []
        : [
            Person(
              id: 'p',
              spaceId: 'sp',
              fullName: ar ? 'ستو فاطمة' : 'Sitto Fatma',
              createdBy: 'me',
            ),
          ],
    recents: recent
        ? (ar ? ['أم علي', 'رمضان', 'ستو'] : ['om ali', 'ramadan', 'sitto'])
        : const [],
    onClearRecents: () {},
    onChanged: (_) {},
    onClear: () {},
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
  await tester.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await tester.pumpAndSettle();
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

void main() {
  setUp(loadAppFonts);

  for (final dark in [false, true]) {
    for (final locale in ['en', 'ar']) {
      final variant = '${dark ? 'dark' : 'light'}_$locale';
      for (final (name, screen) in [
        ('share_home', () => _home(locale)),
        ('search_grouped', () => _search(locale, recent: false)),
        ('search_recent', () => _search(locale, recent: true)),
      ]) {
        testWidgets('${name}_$variant', (tester) async {
          await _shot(
            tester,
            screen(),
            name: '${name}_$variant',
            dark: dark,
            locale: locale,
          );
        });
      }
    }
  }
}
