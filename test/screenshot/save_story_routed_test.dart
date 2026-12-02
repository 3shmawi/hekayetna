@Tags(['golden'])
library;

import 'dart:io';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/network/connectivity_provider.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/core/ui/auth_chrome.dart';
import 'package:family_stories/features/family/data/family_repository.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/photos/data/models.dart';
import 'package:family_stories/features/photos/data/photo_repository.dart';
import 'package:family_stories/features/recording/data/memory_draft_store.dart';
import 'package:family_stories/features/recording/data/recorder_service.dart';
import 'package:family_stories/features/recording/presentation/save_story_page.dart';
import 'package:family_stories/features/settings/data/settings_repository.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:family_stories/features/stories/data/story_saver.dart';
import 'package:family_stories/features/stories/domain/story_topics.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/pump_app.dart';

class _Stories extends Mock implements StoryRepository {}

class _Family extends Mock implements FamilyRepository {}

class _Photos extends Mock implements PhotoRepository {}

class _Recorder extends Mock implements RecorderService {}

class _FakeStory extends Fake implements Story {}

const _space = FamilySpace(id: 'sp1', name: 'Family', inviteCode: 'X');

void main() {
  late _Stories stories;
  late _Family family;
  late _Photos photos;
  late _Recorder recorder;
  late MemoryDraftStore drafts;
  late GoRouter router;
  Story? created;

  setUpAll(() => registerFallbackValue(_FakeStory()));

  late SharedPreferences prefs;

  late File takeFile;

  setUp(() async {
    await loadAppFonts();
    final dir = Directory.systemTemp.createTempSync('savepage_');
    addTearDown(() => dir.deleteSync(recursive: true));
    takeFile = File('${dir.path}/take.wav')..writeAsBytesSync([1, 2, 3, 4]);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    created = null;
    stories = _Stories();
    family = _Family();
    photos = _Photos();
    recorder = _Recorder();
    drafts = MemoryDraftStore();
    await drafts.save(
      StoryDraft(
        id: 'd1',
        filePath: '/tmp/take.wav',
        durationSeconds: 125,
        updatedAt: DateTime(2026),
      ),
    );
    when(
      () => family.getMySpace(),
    ).thenAnswer((_) async => const Success(_space));
    when(() => family.listPersons('sp1')).thenAnswer(
      (_) async => const Success(<Person>[
        Person(id: 'p1', spaceId: 'sp1', fullName: 'Sitto', createdBy: 'u1'),
      ]),
    );
    when(() => family.listMembers('sp1')).thenAnswer(
      (_) async => const Success(<FamilyMember>[
        FamilyMember(
          id: 'm1',
          userId: 'u1',
          displayName: 'Mona',
          role: 'owner',
        ),
        FamilyMember(
          id: 'm2',
          userId: 'u2',
          displayName: 'Omar',
          role: 'member',
        ),
        FamilyMember(
          id: 'm3',
          userId: 'u3',
          displayName: 'Nour',
          role: 'member',
        ),
      ]),
    );
    when(
      () => photos.listPhotos('sp1'),
    ).thenAnswer((_) async => const Success(<Photo>[]));
    when(
      () => stories.getStory(any()),
    ).thenAnswer((_) async => const Success(null));
    when(
      () => stories.audioSize(any()),
    ).thenAnswer((_) async => const Success(null));
    when(
      () => stories.uploadAudio(any(), any()),
    ).thenAnswer((i) async => Success(i.positionalArguments[1] as String));
    when(() => stories.createStory(any())).thenAnswer((i) async {
      created = i.positionalArguments[0] as Story;
      return Success(created!);
    });
    when(
      () => stories.deleteAudio(any()),
    ).thenAnswer((_) async => const Success(null));
    when(() => recorder.waveform).thenReturn(List.filled(64, 30));
    when(() => recorder.discard()).thenAnswer((_) async {});
  });

  Future<void> pump(
    WidgetTester tester, {
    bool online = true,
    Locale locale = const Locale('en'),
    Size size = const Size(375, 812),
    double textScale = 1,
    bool dark = false,
    double keyboard = 0,
    TargetPlatform? platform,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    router = GoRouter(
      initialLocation: '/record/new-story/d1',
      routes: [
        GoRoute(
          path: '/record/new-story/:id',
          builder: (_, state) =>
              SaveStoryPage(draftId: state.pathParameters['id']!),
        ),
        GoRoute(path: '/record', builder: (_, _) => const Text('RECORD PAGE')),
        GoRoute(path: '/stories', builder: (_, _) => const Text('FEED PAGE')),
        GoRoute(
          path: '/stories/:id',
          builder: (_, state) => Text('STORY ${state.pathParameters['id']}'),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          draftStoreProvider.overrideWithValue(drafts),
          settingsRepositoryProvider.overrideWithValue(
            SettingsRepository(prefs),
          ),
          familyRepositoryProvider.overrideWithValue(family),
          photoRepositoryProvider.overrideWithValue(photos),
          storyRepositoryProvider.overrideWithValue(stories),
          recorderServiceProvider.overrideWithValue(recorder),
          currentUserIdProvider.overrideWithValue('u1'),
          onlineProvider.overrideWith((ref) => Stream.value(online)),
          storySaverProvider.overrideWithValue(
            StorySaver(
              stories: stories,
              family: family,
              drafts: drafts,
              userId: 'u1',
              joinTake: (_) async => takeFile.path,
            ),
          ),
        ],
        child: ScreenUtilInit(
          designSize: AppDimens.designSize,
          builder: (context, _) => MaterialApp.router(
            locale: locale,
            theme: (dark ? AppTheme.dark : AppTheme.light).copyWith(
              platform: platform,
            ),
            routerConfig: router,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
                viewInsets: EdgeInsets.only(bottom: keyboard),
              ),
              child: child!,
            ),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> shot(WidgetTester tester, String name) => expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('evidence/save_story_$name.png'),
  );

  for (final locale in const ['en', 'ar']) {
    for (final dark in const [false, true]) {
      final t = dark ? 'dark' : 'light';
      testWidgets('frame $locale $t', (tester) async {
        SharedPreferences.setMockInitialValues({'settings.locale': locale});
        prefs = await SharedPreferences.getInstance();
        await pump(tester, locale: Locale(locale), dark: dark);
        await shot(tester, 'frame_${locale}_$t');
      });
    }
  }

  // Design System parity: the artboard WhoCanListen, filled in as it shows
  // (title, narrator, topic, three people), on both platforms.
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final (locale, dark) in const [('en', false), ('ar', true)]) {
      if (dark && platform == TargetPlatform.android) continue;
      final tag = '$locale${dark ? '_dark' : ''}_${platform.name}';
      testWidgets('parity $tag', (tester) async {
        SharedPreferences.setMockInitialValues({'settings.locale': locale});
        prefs = await SharedPreferences.getInstance();
        await pump(
          tester,
          locale: Locale(locale),
          dark: dark,
          platform: platform,
        );
        await tester.enterText(
          find.byType(TextField).first,
          'The first Om Ali',
        );
        await tester.tap(find.byType(VisibilityOptionCard).at(1));
        await tester.pumpAndSettle();
        for (final name in ['Mona', 'Omar', 'Nour']) {
          await tester.tap(find.widgetWithText(AppChip, name));
        }
        await tester.pumpAndSettle();
        final l10n = lookupAppLocalizations(Locale(locale));
        final topic = topicLabel(l10n, 'ramadan_eid_traditions');
        for (final (anchor, label) in [
          (topic, topic),
          (
            locale == 'en' ? l10n.narrators.toUpperCase() : l10n.narrators,
            'Sitto',
          ),
        ]) {
          final chip = find.widgetWithText(AppChip, label);
          await tester.scrollUntilVisible(
            find.text(anchor),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(chip.first);
          await tester.pumpAndSettle();
          await tester.tap(chip.first);
          await tester.pumpAndSettle();
        }
        await tester.pumpAndSettle();
        await tester.drag(find.byType(Scrollable).first, const Offset(0, 4000));
        await tester.pumpAndSettle();
        await shot(tester, 'parity_$tag');
      });
    }
  }

  testWidgets('small 160% en light', (tester) async {
    await pump(tester, size: const Size(320, 640), textScale: 1.6);
    await shot(tester, 'small_en_light');
  });

  testWidgets('keyboard on the title, en light', (tester) async {
    await pump(tester, keyboard: 280);
    await tester.showKeyboard(find.byType(TextField).first);
    await tester.enterText(
      find.byType(TextField).first,
      'Grandpa and the boat',
    );
    await tester.pumpAndSettle();
    await shot(tester, 'keyboard_en_light');
  });

  testWidgets('empty title error, ar dark', (tester) async {
    SharedPreferences.setMockInitialValues({'settings.locale': 'ar'});
    prefs = await SharedPreferences.getInstance();
    await pump(tester, locale: const Locale('ar'), dark: true);
    await tester.tap(find.byType(AppButton).last);
    await tester.pumpAndSettle();
    await shot(tester, 'error_ar_dark');
  });

  testWidgets('visibility scrolled, en light, whole family', (tester) async {
    await pump(tester);
    await tester.scrollUntilVisible(
      find.text('The whole family'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('The whole family'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('The whole family'));
    await tester.pumpAndSettle();
    await shot(tester, 'visibility_en_light');
  });

  testWidgets('visibility scrolled, ar dark, default only me', (tester) async {
    SharedPreferences.setMockInitialValues({'settings.locale': 'ar'});
    prefs = await SharedPreferences.getInstance();
    await pump(tester, locale: const Locale('ar'), dark: true);
    await tester.scrollUntilVisible(
      find.byType(VisibilityPicker),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await shot(tester, 'visibility_ar_dark');
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final label in ['Approximate date or period', 'Year (optional)']) {
      testWidgets('keyboard on "$label", $platform: field above Save', (
        tester,
      ) async {
        await pump(tester, keyboard: 280, platform: platform);
        await tester.scrollUntilVisible(
          find.text(label),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        final field = find.descendant(
          of: find.ancestor(
            of: find.text(label),
            matching: find.byType(AuthField),
          ),
          matching: find.byType(TextField),
        );
        await tester.ensureVisible(field);
        await tester.pumpAndSettle();
        await tester.showKeyboard(field);
        await tester.enterText(field, '1968');
        await tester.pumpAndSettle();
        final fieldRect = tester.getRect(field);
        final saveRect = tester.getRect(find.byType(AppButton).last);
        expect(fieldRect.bottom, lessThanOrEqualTo(saveRect.top));
        expect(saveRect.bottom, lessThanOrEqualTo(812 - 280 + 100));
        expect(fieldRect.top, greaterThan(0));
        final n = label.startsWith('Year') ? 'year' : 'date';
        await shot(tester, 'keyboard_${n}_${platform.name}');
      });
    }
  }
}
