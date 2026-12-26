// ignore_for_file: lines_longer_than_80_chars -- long sample titles
@Tags(['golden'])
library;

import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/features/memories/domain/memory.dart';
import 'package:family_stories/features/memories/presentation/memories_row.dart';
import 'package:family_stories/features/memories/presentation/memory_copy.dart';
import 'package:family_stories/features/memories/presentation/reminders_view.dart';
import 'package:family_stories/features/settings/data/app_settings.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_view.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/pump_app.dart';
import '../helpers/remembrance.dart';

/// Spec 15: the memories row on Home (with long titles) and Settings ›
/// Reminders, in light and dark, English and Arabic.
///
///   flutter test --update-goldens test/golden/memories_golden_test.dart
Widget _home(String locale) {
  final ar = locale == 'ar';
  final s = lookupAppLocalizations(Locale(locale));
  final names = {
    'fatma': ar ? 'ستو فاطمة' : 'Sitto Fatma',
    'giddu': ar ? 'جدو محمود' : 'Giddu Mahmoud',
  };
  Story told(String id, String title) => Story(
    id: id,
    spaceId: 'sp',
    title: title,
    visibility: StoryVisibility.family,
    audioPath: 'a/$id',
    durationSeconds: 724,
    createdBy: 'me',
    createdAt: DateTime(2025, 12, 21),
    narratorIds: const ['fatma'],
  );
  final long = ar
      ? 'إزاي جدو علي مشي من شبرا للسيدة زينب في المطر عشان يطلب إيد ستو'
      : 'How Giddu Ali walked from Shubra to Sayeda Zeinab in the rain to ask for Sitto’s hand';
  final memories = [
    Memory(
      kind: MemoryKind.anniversary,
      id: 'giddu',
      person: remembered(name: names['giddu']!),
      story: told('a', ar ? 'أول أم علي' : 'The first Om Ali'),
      passed: true,
    ),
    Memory(
      kind: MemoryKind.birthday,
      id: 'giddu',
      person: remembered(name: names['giddu']!),
    ),
    Memory(
      kind: MemoryKind.onThisDay,
      id: 'b',
      story: told('b', long),
      years: 2,
    ),
  ];
  return HomeView(
    stories: AsyncData([told('x', ar ? 'ليالي رمضان' : 'Ramadan nights')]),
    now: DateTime(2026, 12, 21, 12),
    lastVisit: DateTime(2025),
    selectedNarratorId: null,
    personNames: names,
    familyName: ar ? 'عيلة العشماوي' : 'The Ashmawy family',
    isSoloFamily: false,
    currentUserId: 'me',
    player: const PlayerState(),
    memoriesSlot: MemoriesRow(
      cards: [
        for (final m in memories) memoryCard(s, Locale(locale), m, names),
      ],
      onOpen: (_) {},
      onHide: (_) {},
      onFewer: (_) {},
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

Widget _reminders({bool push = false}) => RemindersView(
  // Spec 17: the push switch, shown only with a push service.
  onPush: push ? (_) {} : null,
  settings: const AppSettings(),
  allowed: false,
  onMaster: (_) {},
  onKind: (_, {required on}) {},
  onTime: (_) {},
  onNames: (_) {},
  onAllow: () {},
);

Future<void> _shot(
  WidgetTester tester,
  Widget home, {
  required String name,
  required bool dark,
  required String locale,
  required Size size,
}) async {
  tester.view
    ..physicalSize = size * 2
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
      testWidgets('memories_home_$variant', (tester) async {
        await _shot(
          tester,
          _home(locale),
          name: 'memories_home_$variant',
          dark: dark,
          locale: locale,
          size: const Size(375, 812),
        );
      });
      testWidgets('memories_reminders_$variant', (tester) async {
        await _shot(
          tester,
          _reminders(),
          name: 'memories_reminders_$variant',
          dark: dark,
          locale: locale,
          size: const Size(375, 1220),
        );
      });
      testWidgets('push_reminders_$variant', (tester) async {
        await _shot(
          tester,
          _reminders(push: true),
          name: 'push_reminders_$variant',
          dark: dark,
          locale: locale,
          size: const Size(375, 1460),
        );
      });
    }
  }
}
