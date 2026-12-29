// ignore_for_file: lines_longer_than_80_chars -- long sample titles
@Tags(['golden'])
library;

import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_view.dart';
import 'package:family_stories/features/stories/presentation/home/widgets/home_loading_view.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/pump_app.dart';

/// Home v2 (spec 11, AC-3 and AC-9): content (R4Home), long content
/// (R4Long), a new family (R4NewFamily), loading and error, in light and
/// dark, English and Arabic; plus a 320 wide phone at 200 % text.
///
///   flutter test --update-goldens test/golden/home_v2_golden_test.dart

final _now = DateTime(2026, 12, 6, 12);
final _visit = DateTime(2026, 12, 5, 8);

Map<String, String> _names(bool ar, {required bool long}) => {
  'fatma': ar ? 'ستو فاطمة' : 'Sitto Fatma',
  'ali': ar ? 'جدو علي' : 'Giddu Ali',
  'mama': ar ? 'ماما' : 'Mama',
  'hassan': ar ? 'عمو حسن' : 'Uncle Hassan',
  'nour': ar ? 'نور' : 'Nour',
  'omar': ar ? 'عمر' : 'Omar',
  'samira': ar
      ? 'طنط سميرة عبد الرحمن عبد الحميد العشماوي'
      : 'Tante Samira Abdel-Rahman El-Ashmawy',
  'zeinab': ar ? 'جدة زينب' : 'Great-grandma Zeinab',
  'mahmoud': ar ? 'عمو محمود' : 'Uncle Mahmoud',
  if (long)
    'abdelhamid': ar
        ? 'جدو الكبير عبد الحميد العشماوي'
        : 'Great-grandpa Abdel-Hamid El-Ashmawy',
};

Story _story(
  String id,
  DateTime at,
  String title, {
  List<String> narrators = const ['fatma'],
  List<String> people = const [],
  String? topic = 'ramadan_eid_traditions',
  int seconds = 724,
}) => Story(
  id: id,
  spaceId: 'sp',
  title: title,
  visibility: StoryVisibility.family,
  audioPath: 'a/$id.wav',
  durationSeconds: seconds,
  createdBy: 'me',
  createdAt: at,
  topic: topic,
  narratorIds: narrators,
  peopleIds: people,
);

List<Story> _content(bool ar) => [
  _story(
    'a',
    DateTime(2026, 12, 6, 9),
    ar ? 'أول أم علي' : 'The first Om Ali',
    people: ['zeinab', 'ali'],
  ),
  _story(
    'b',
    DateTime(2026, 12, 5, 20),
    ar
        ? 'إزاي جدو قابل ستو في ترام شبرا ونزلوا نفس المحطة'
        : 'How Giddu met Sitto on the tram to Shubra',
    narrators: ['ali'],
    people: ['fatma', 'mahmoud'],
    topic: 'how_parents_met',
    seconds: 511,
  ),
  _story(
    'c',
    DateTime(2026, 12, 5, 10),
    ar ? 'ليالي رمضان في شارعنا القديم' : 'Ramadan nights on our old street',
    narrators: ['mama'],
    people: ['fatma', 'ali', 'hassan', 'nour', 'omar'],
    seconds: 347,
  ),
  _story(
    'd',
    DateTime(2026, 11, 12),
    ar ? 'السنة اللي نقلنا فيها إسكندرية' : 'The year we moved to Alexandria',
    narrators: ['hassan'],
    people: ['ali', 'mama'],
    topic: 'life_events',
    seconds: 920,
  ),
  _story(
    'e',
    DateTime(2026, 11, 8),
    ar ? 'نصايح ستو للأحفاد' : 'Sitto’s advice for the grandchildren',
    topic: 'lessons_for_future',
    seconds: 192,
  ),
];

List<Story> _long(bool ar) => [
  _story(
    'l1',
    DateTime(2026, 12, 6, 9),
    ar
        ? 'إزاي جدو علي مشي من شبرا للسيدة زينب في المطر عشان يطلب إيد ستو، وأبوها قال له إيه على الباب'
        : 'How Giddu Ali walked from Shubra to Sayeda Zeinab in the rain to ask for Sitto’s hand, and what her father said at the door',
    narrators: ['ali'],
    people: ['fatma', 'abdelhamid', 'mahmoud'],
    topic: 'how_parents_met',
    seconds: 2538,
  ),
  _story(
    'l2',
    DateTime(2026, 12, 6, 8),
    ar
        ? 'كل عيد في البيت الكبير في شبرا، من ليلة الوقفة لحد ما آخر ضيف يمشي'
        : 'Every Eid at the big house in Shubra, from the night before until the last visitor left',
    narrators: ['fatma', 'ali', 'mama', 'hassan'],
    people: [
      'fatma',
      'ali',
      'mama',
      'hassan',
      'nour',
      'omar',
      'samira',
      'mahmoud',
      'zeinab',
    ],
    seconds: 4065,
  ),
  _story(
    'l3',
    DateTime(2026, 12, 5, 18),
    ar
        ? 'أول يوم ليا مدرّسة في مدرسة البنات في طنطا'
        : 'My first day teaching at the girls’ school in Tanta',
    narrators: ['samira'],
    people: ['nour'],
    topic: 'life_events',
    seconds: 542,
  ),
  // The board says "128 new": the rest are quiet fillers below the fold.
  for (var i = 0; i < 125; i++)
    _story('f$i', DateTime(2026, 12, 5, 9), 'Filler $i'),
];

enum _State { content, long, empty, loading, error }

Widget _home(_State state, {required bool ar}) {
  final stories = switch (state) {
    _State.content => AsyncData(_content(ar)),
    _State.long => AsyncData(_long(ar)),
    _State.empty => const AsyncData<List<Story>>([]),
    _State.loading => const AsyncLoading<List<Story>>(),
    _State.error => const AsyncError<List<Story>>(
      NetworkFailure(),
      StackTrace.empty,
    ),
  };
  final playing = state == _State.content;
  return HomeView(
    stories: stories,
    now: _now,
    lastVisit: _visit,
    selectedNarratorId: null,
    personNames: _names(ar, long: state == _State.long),
    familyName: ar ? 'عيلة العشماوي' : 'The Ashmawy family',
    isSoloFamily: state == _State.empty,
    currentUserId: 'me',
    player: playing
        ? const PlayerState(
            storyId: 'a',
            status: PlayerStatus.playing,
            position: Duration(seconds: 291),
            duration: Duration(seconds: 724),
          )
        : const PlayerState(),
    onInvite: () {},
    onSearch: () {},
    onPerson: (_) {},
    onPlay: (_) {},
    onOpen: (_) {},
    onMenuAction: (_, _) {},
    onRefresh: () async {},
    onRetry: () {},
    onSeeQuestions: () {},
  );
}

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  required ThemeMode mode,
  required String locale,
  Size size = const Size(375, 812),
  double textScale = 1,
}) async {
  tester.view
    ..physicalSize = size * 2
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppUi.testWrap(
      ScreenUtilInit(
        designSize: AppDimens.designSize,
        builder: (context, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: Locale(locale),
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: mode,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: TextScaler.linear(textScale),
            ),
            child: child!,
          ),
          home: home,
        ),
      ),
    ),
  );
  // Decode the header's icon for real, so no test depends on an earlier one
  // having filled the image cache.
  await tester.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await tester.pumpAndSettle();
}

void main() {
  setUp(loadAppFonts);

  for (final state in _State.values) {
    for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
      for (final locale in const ['en', 'ar']) {
        final variant = 'home_v2_${state.name}_${mode.name}_$locale';
        testWidgets(variant, (tester) async {
          await _pump(
            tester,
            ProviderScope(child: _home(state, ar: locale == 'ar')),
            mode: mode,
            locale: locale,
          );
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('goldens/$variant.png'),
          );
        });
      }
    }
  }

  // The first open, before the space is known.
  for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
    for (final locale in const ['en', 'ar']) {
      final variant = 'home_first_open_${mode.name}_$locale';
      testWidgets(variant, (tester) async {
        await _pump(
          tester,
          const HomeLoadingView(),
          mode: mode,
          locale: locale,
        );
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/$variant.png'),
        );
      });
    }
  }

  testWidgets('home_v2_long_320_text200', (tester) async {
    await _pump(
      tester,
      ProviderScope(child: _home(_State.long, ar: false)),
      mode: ThemeMode.light,
      locale: 'en',
      size: const Size(320, 640),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/home_v2_long_320_text200.png'),
    );
  });
}
