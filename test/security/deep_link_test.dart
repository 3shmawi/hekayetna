import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/core/media/audio_library.dart';
import 'package:family_stories/core/router/app_redirect.dart';
import 'package:family_stories/core/router/app_router.dart';
import 'package:family_stories/core/router/not_found_page.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/auth/presentation/account_page.dart';
import 'package:family_stories/features/auth/presentation/sign_in_page.dart';
import 'package:family_stories/features/elder/data/elder_mode.dart';
import 'package:family_stories/features/elder/presentation/elder_home_page.dart';
import 'package:family_stories/features/export/data/export_flag.dart';
import 'package:family_stories/features/export/data/story_exporter.dart';
import 'package:family_stories/features/export/presentation/export_page.dart';
import 'package:family_stories/features/export/presentation/export_providers.dart';
import 'package:family_stories/features/family/data/pending_join.dart';
import 'package:family_stories/features/family/data/remembrance_flag.dart';
import 'package:family_stories/features/family/domain/invite_code.dart';
import 'package:family_stories/features/family/presentation/family_screens.dart';
import 'package:family_stories/features/family/presentation/join_entry_screen.dart';
import 'package:family_stories/features/family/presentation/join_screen.dart';
import 'package:family_stories/features/memories/data/memories_flag.dart';
import 'package:family_stories/features/memories/presentation/reminders_page.dart';
import 'package:family_stories/features/prompts/data/prompt_library_loader.dart';
import 'package:family_stories/features/recording/data/memory_draft_store.dart';
import 'package:family_stories/features/recording/presentation/record_page.dart';
import 'package:family_stories/features/settings/data/app_settings.dart';
import 'package:family_stories/features/settings/data/settings_repository.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/settings/presentation/settings_page.dart';
import 'package:family_stories/features/settings/presentation/storage_page.dart';
import 'package:family_stories/features/stories/presentation/story_feed_page.dart';
import 'package:family_stories/features/stories/presentation/story_page.dart';
import 'package:family_stories/features/stories/presentation/story_search_page.dart';
import 'package:family_stories/features/transcripts/data/transcripts_flag.dart';
import 'package:family_stories/features/transcripts/presentation/transcript_page.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/elder_app.dart' show elderPrompts;
import '../helpers/fake_library.dart';
import '../helpers/pump_app.dart' show l10nEn;

/// Deep links are untrusted input: unknown or crafted paths must land on a
/// safe screen, never crash or open something unexpected.
void main() {
  late SettingsRepository settings;

  setUp(() async {
    demoModeSignedInOverride = false;
    SharedPreferences.setMockInitialValues({});
    settings = SettingsRepository(await SharedPreferences.getInstance());
  });
  tearDown(() => demoModeSignedInOverride = null);

  Future<void> pumpRouter(
    WidgetTester tester, {
    FakeLibrary? library,
    bool remembrance = false,
    bool memories = false,
    Duration flagDelay = Duration.zero,
    bool export = false,
    bool transcripts = false,
  }) async {
    tester.view
      ..physicalSize = const Size(1125, 2436)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    // The Home's invite button pulses for ever; pumpAndSettle needs an end.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          draftStoreProvider.overrideWithValue(MemoryDraftStore()),
          settingsRepositoryProvider.overrideWithValue(settings),
          if (remembrance)
            remembranceEnabledProvider.overrideWith((ref) async => true),
          memoriesEnabledProvider.overrideWith((ref) async {
            if (flagDelay > Duration.zero) {
              await Future<void>.delayed(flagDelay);
            }
            return memories;
          }),
          exportArchiveEnabledProvider.overrideWith((ref) async => export),
          transcriptsEnabledProvider.overrideWith((ref) async => transcripts),
          // No plugin: the page only has to open.
          exportPlanProvider.overrideWith(
            (ref) async => const ExportPlan(stories: []),
          ),
          // The app's loader needs real async.
          promptLibraryProvider.overrideWith((ref) => elderPrompts),
          if (library != null) audioLibraryProvider.overrideWithValue(library),
        ],
        child: AppUi.testWrap(
          ScreenUtilInit(
            designSize: AppDimens.designSize,
            builder: (context, _) => MaterialApp.router(
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              routerConfig: appRouter,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('unknown and crafted paths show the not-found page', (
    tester,
  ) async {
    await pumpRouter(tester);

    for (final path in [
      '/does-not-exist',
      '/settings/../../etc/passwd',
      '/%2e%2e/admin',
    ]) {
      appRouter.go(path);
      await tester.pumpAndSettle();
      expect(find.byType(NotFoundPage), findsOneWidget, reason: path);
    }
  });

  testWidgets('query parameters cannot redirect the app', (tester) async {
    await pumpRouter(tester);

    appRouter.go('/?redirect=https://evil.example.com');
    await tester.pumpAndSettle();

    // Signed out, the app lands on its own sign-in screen: the crafted
    // query never leaves the app.
    expect(find.byType(SignInPage), findsOneWidget);
  });

  group('elder mode', () {
    tearDown(() {
      ElderMode.active.value = false;
      Auth.user.value = null;
    });

    testWidgets('on: crafted links land on the elder screens or nowhere', (
      tester,
    ) async {
      Auth.user.value = const AppUser(id: 'demo-user');
      ElderMode.active.value = true;
      await settings.save(const AppSettings(elderPersonId: 'p-sitto'));
      await pumpRouter(tester);

      for (final path in [
        '/stories/s1',
        '/record/new-story/d1',
        '/family/manage',
        '/settings?redirect=https://evil.example.com',
        '/easy/../settings',
        '/easy/settings',
        '/easygoing',
        '/easy/%2e%2e/account',
        '/join/<script>',
        '/easy?from=//evil.example.com',
      ]) {
        appRouter.go(path);
        await tester.pumpAndSettle();
        expect(find.byType(ElderHomePage), findsOneWidget, reason: path);
        expect(find.byType(SettingsPage), findsNothing, reason: path);
        expect(tester.takeException(), isNull, reason: path);
      }
    });

    testWidgets('signed out: the elder screens ask to sign in', (tester) async {
      ElderMode.active.value = true;
      await pumpRouter(tester);

      for (final path in ['/easy', '/easy/record', '/easy/listen']) {
        appRouter.go(path);
        await tester.pumpAndSettle();
        expect(find.byType(SignInPage), findsOneWidget, reason: path);
        expect(find.byType(ElderHomePage), findsNothing, reason: path);
      }
    });

    testWidgets('off: elder links open the normal app', (tester) async {
      Auth.user.value = const AppUser(id: 'demo-user');
      await pumpRouter(tester);

      for (final path in [
        '/easy',
        '/easy/record',
        '/easy/listen?id=../../account',
      ]) {
        appRouter.go(path);
        await tester.pumpAndSettle();
        expect(find.byType(StoryFeedPage), findsOneWidget, reason: path);
        expect(find.byType(ElderHomePage), findsNothing, reason: path);
      }
    });
  });

  group('download our stories', () {
    tearDown(() {
      ElderMode.active.value = false;
      Auth.user.value = null;
    });

    testWidgets('signed out: asks to sign in', (tester) async {
      await pumpRouter(tester, export: true);

      appRouter.go('/settings/export');
      await tester.pumpAndSettle();

      expect(find.byType(SignInPage), findsOneWidget);
      expect(find.byType(ExportPage), findsNothing);
    });

    testWidgets('flag off: opens Settings', (tester) async {
      Auth.user.value = const AppUser(id: 'demo-user');
      await pumpRouter(tester);

      appRouter.go('/settings/export');
      await tester.pumpAndSettle();

      expect(find.byType(SettingsPage), findsOneWidget);
      expect(find.byType(ExportPage), findsNothing);
      expect(find.byKey(const Key('settings_export')), findsNothing);
    });

    testWidgets('crafted text starts nothing and leads nowhere else', (
      tester,
    ) async {
      Auth.user.value = const AppUser(id: 'demo-user');
      await pumpRouter(tester, export: true);

      appRouter.go(
        '/settings/export?start=true&to=/etc/passwd'
        '&redirect=https://evil.example.com',
      );
      await tester.pumpAndSettle();
      expect(find.byType(ExportPage), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);

      appRouter.go('/settings/export/..%2F..%2Faccount');
      await tester.pumpAndSettle();
      expect(find.byType(NotFoundPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('elder mode sends it to the elder home', (tester) async {
      Auth.user.value = const AppUser(id: 'demo-user');
      ElderMode.active.value = true;
      await settings.save(const AppSettings(elderPersonId: 'p-sitto'));
      await pumpRouter(tester, export: true);

      appRouter.go('/settings/export');
      await tester.pumpAndSettle();

      expect(find.byType(ElderHomePage), findsOneWidget);
      expect(find.byType(ExportPage), findsNothing);
    });
  });

  group('memories', () {
    tearDown(() {
      ElderMode.active.value = false;
      Auth.user.value = null;
    });

    testWidgets('hostile or unknown memory links go Home', (tester) async {
      Auth.user.value = const AppUser(id: 'demo-user');
      await pumpRouter(tester, memories: true);

      for (final path in [
        '/memories/on_this_day/nobody',
        '/memories/nope/s-om-ali',
        '/memories/on_this_day/%3Cscript%3E',
        '/memories/on_this_day/..%2F..%2Faccount',
        "/memories/birthday/p-giddu';drop table persons;--",
        '/memories/birthday/nobody',
        '/memories/birthday/p-sitto', // no birth date: nothing to say
        '/memories/anniversary/p-sitto', // alive
        '/memories/question/not-a-question',
        '/memories/on_this_day/${'a' * 5000}',
        '/memories/on_this_day/s-om-ali%00',
      ]) {
        appRouter.go(path);
        await tester.pumpAndSettle();
        expect(find.byType(StoryFeedPage), findsOneWidget, reason: path);
        expect(find.byType(StoryPage), findsNothing, reason: path);
        expect(find.byType(PersonDetailScreen), findsNothing, reason: path);
        expect(tester.takeException(), isNull, reason: path);
      }
    });

    testWidgets('a good link opens it, query text is ignored', (tester) async {
      Auth.user.value = const AppUser(id: 'demo-user');
      await pumpRouter(tester, memories: true);

      appRouter.go(
        '/memories/on_this_day/s-om-ali?redirect=https://evil.example.com',
      );
      await tester.pumpAndSettle();

      expect(find.byType(StoryPage), findsOneWidget);
    });

    testWidgets('flag off: memory links and Reminders are not there', (
      tester,
    ) async {
      Auth.user.value = const AppUser(id: 'demo-user');
      await pumpRouter(tester);

      appRouter.go('/memories/on_this_day/s-om-ali');
      await tester.pumpAndSettle();
      expect(find.byType(StoryFeedPage), findsOneWidget);
      expect(find.byType(StoryPage), findsNothing);

      appRouter.go('/settings/reminders');
      await tester.pumpAndSettle();
      expect(find.byType(SettingsPage), findsOneWidget);
      expect(find.byType(RemindersPage), findsNothing);
    });

    testWidgets('flag off but still loading: Reminders never opens', (
      tester,
    ) async {
      Auth.user.value = const AppUser(id: 'demo-user');
      await pumpRouter(tester, flagDelay: const Duration(seconds: 1));

      appRouter.go('/settings/reminders');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(RemindersPage), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsPage), findsOneWidget);
      expect(find.byType(RemindersPage), findsNothing);
    });

    testWidgets('signed out: asks to sign in, opens nothing', (tester) async {
      await pumpRouter(tester, memories: true);

      appRouter.go('/memories/on_this_day/s-om-ali');
      await tester.pumpAndSettle();

      expect(find.byType(SignInPage), findsOneWidget);
      expect(find.byType(StoryPage), findsNothing);
    });

    testWidgets('elder mode sends a memory link to the elder home', (
      tester,
    ) async {
      Auth.user.value = const AppUser(id: 'demo-user');
      ElderMode.active.value = true;
      await settings.save(const AppSettings(elderPersonId: 'p-sitto'));
      await pumpRouter(tester, memories: true);

      appRouter.go('/memories/on_this_day/s-om-ali');
      await tester.pumpAndSettle();

      expect(find.byType(ElderHomePage), findsOneWidget);
      expect(find.byType(StoryPage), findsNothing);
    });
  });

  group('sign-in', () {
    tearDown(() => Auth.user.value = null);

    testWidgets('signed-out users cannot open signed-in-only screens', (
      tester,
    ) async {
      await pumpRouter(tester);

      for (final path in [
        '/account',
        '/account/anything',
        '/new-password',
        '/family/manage',
        '/family/manage/../../account',
        '/stories/search',
        '/stories/search?q=%3Cscript%3E&from=https://evil.example.com',
      ]) {
        appRouter.go(path);
        await tester.pumpAndSettle();
        expect(find.byType(SignInPage), findsOneWidget, reason: path);
        expect(find.byType(AccountPage), findsNothing, reason: path);
      }
    });

    testWidgets('search opens signed in; crafted queries are ignored', (
      tester,
    ) async {
      Auth.user.value = const AppUser(id: 'user-1');
      await pumpRouter(tester);

      for (final path in [
        '/stories/search',
        '/stories/search?q=%3Cscript%3Ealert(1)%3C/script%3E',
        '/stories/search?q=${'a' * 5000}',
        '/stories/search?q=.*[(&redirect=https://evil.example.com',
        '/stories/search?from=//evil.example.com&from=/sign-in',
        '/stories/search/',
      ]) {
        appRouter.go(path);
        await tester.pumpAndSettle();
        expect(find.byType(StorySearchPage), findsOneWidget, reason: path);
        expect(find.byType(StoryPage), findsNothing, reason: path);
        expect(find.byType(NotFoundPage), findsNothing, reason: path);
        expect(tester.takeException(), isNull, reason: path);
      }
    });

    testWidgets('a crafted memory or person view is ignored', (tester) async {
      Auth.user.value = const AppUser(id: 'demo-user');
      await pumpRouter(tester, remembrance: true);

      for (final about in [
        'nobody',
        'p-sitto', // alive
        "p-giddu'; drop table persons; --",
        '<script>alert(1)</script>',
        'a' * 5000,
        '',
      ]) {
        appRouter.go(
          Uri(path: '/record', queryParameters: {'about': about}).toString(),
        );
        await tester.pumpAndSettle();
        expect(find.byType(RecordPage), findsOneWidget, reason: about);
        expect(find.byKey(const Key('record_memory')), findsNothing);
        expect(tester.takeException(), isNull, reason: about);
      }

      for (final path in [
        '/family/people/p-giddu?view=%3Cscript%3E',
        '/family/people/p-giddu?view=details&view=//evil.example.com',
        '/family/people/nobody?view=details',
        '/family/people/${'a' * 5000}',
      ]) {
        appRouter.go(path);
        await tester.pumpAndSettle();
        expect(find.byType(PersonDetailScreen), findsOneWidget, reason: path);
        expect(tester.takeException(), isNull, reason: path);
      }
    });

    testWidgets('a memory link pre-fills, and works again once removed', (
      tester,
    ) async {
      Auth.user.value = const AppUser(id: 'demo-user');
      await pumpRouter(tester, remembrance: true);

      for (var i = 0; i < 2; i++) {
        appRouter.go('/record?about=p-giddu');
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('record_memory')), findsOneWidget);

        await tester.tap(find.byKey(const Key('record_memory')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('record_memory')), findsNothing);
        expect(
          appRouter.routerDelegate.currentConfiguration.uri.toString(),
          '/record',
        );
      }
    });

    testWidgets('?from= after sign-in never leaves the app', (tester) async {
      Auth.user.value = const AppUser(id: 'user-1');
      await pumpRouter(tester);

      for (final from in [
        '//evil.example.com',
        'https://evil.example.com',
        r'/\evil.example.com',
      ]) {
        appRouter.go(
          Uri(path: '/sign-in', queryParameters: {'from': from}).toString(),
        );
        await tester.pumpAndSettle();
        expect(find.byType(StoryFeedPage), findsOneWidget, reason: from);
      }
    });

    testWidgets('storage opens settings while the feature is off', (
      tester,
    ) async {
      Auth.user.value = const AppUser(id: 'user-1');
      await pumpRouter(tester);

      for (final path in [
        '/settings/storage',
        '/settings/storage?redirect=https://evil.example.com',
      ]) {
        appRouter.go(path);
        await tester.pumpAndSettle();
        expect(find.byType(SettingsPage), findsOneWidget, reason: path);
        expect(find.byType(StoragePage), findsNothing, reason: path);
      }
    });

    testWidgets('storage opens when on; crafted paths do not', (tester) async {
      await pumpRouter(tester, library: FakeLibrary(const AudioShelf()));

      appRouter.go('/settings/storage?limit=999999&from=//evil.example.com');
      await tester.pumpAndSettle();
      expect(find.byType(StoragePage), findsOneWidget);

      appRouter.go('/settings/storage/../../account');
      await tester.pumpAndSettle();
      expect(find.byType(SignInPage), findsOneWidget);
      appRouter.go('/settings/storage/delete');
      await tester.pumpAndSettle();
      expect(find.byType(NotFoundPage), findsOneWidget);
    });

    testWidgets('/j/<code> is the join flow; hostile codes go nowhere', (
      tester,
    ) async {
      Auth.user.value = const AppUser(id: 'demo-user');
      await pumpRouter(tester);

      appRouter.go('/j/7K4QM9X');
      await tester.pumpAndSettle();
      expect(find.byType(JoinScreen), findsOneWidget);

      for (final path in [
        '/j/%3Cscript%3Ealert(1)%3C%2Fscript%3E',
        '/j/${'A' * 3000}',
        '/j/7K4QM9X?redirect=https://evil.example.com&via=%3Cx%3E',
        'familystories://join/..%2F..%2Fetc',
      ]) {
        appRouter.go(path);
        await tester.pumpAndSettle();
        expect(find.byType(JoinScreen), findsOneWidget, reason: path);
        expect(tester.takeException(), isNull, reason: path);
      }
      for (final path in ['/j', '/j/a/b', 'familystories://evil.example.com']) {
        appRouter.go(path);
        await tester.pumpAndSettle();
        expect(find.byType(NotFoundPage), findsOneWidget, reason: path);
      }
    });

    testWidgets('signed out, an invite link asks to sign in first', (
      tester,
    ) async {
      Auth.user.value = null;
      await pumpRouter(tester);

      for (final path in ['/j/7K4QM9X', 'familystories://join/7K4QM9X']) {
        appRouter.go(path);
        await tester.pumpAndSettle();
        expect(find.byType(SignInPage), findsOneWidget, reason: path);
      }
    });

    testWidgets('/join opens Home while the flag is off', (tester) async {
      Auth.user.value = const AppUser(id: 'user-1');
      await pumpRouter(tester);

      appRouter.go('/join');
      await tester.pumpAndSettle();
      expect(find.byType(StoryFeedPage), findsOneWidget);

      PendingJoin.enabled = true;
      addTearDown(PendingJoin.reset);
      appRouter.go('/join?code=%3Cscript%3E&from=//evil.example.com');
      await tester.pumpAndSettle();
      expect(find.byType(JoinEntryScreen), findsOneWidget);

      // A stored invite opens its confirm screen; Cancel forgets it.
      PendingJoin.load(await SharedPreferences.getInstance(), enabled: true);
      PendingJoin.save(const ShortInviteCode('7K4QM9X'));
      appRouter.go('/settings');
      await tester.pumpAndSettle();
      appRouter.go('/join');
      await tester.pumpAndSettle();
      expect(find.byType(JoinScreen), findsOneWidget);
      await tester.tap(find.text(l10nEn.cancel));
      await tester.pumpAndSettle();
      expect(PendingJoin.code, isNull);
      expect(find.byType(StoryFeedPage), findsOneWidget);
    });
  });

  group('the words of a story', () {
    tearDown(() {
      ElderMode.active.value = false;
      Auth.user.value = null;
    });

    testWidgets('crafted links show no words and never crash', (tester) async {
      Auth.user.value = const AppUser(id: 'demo-user');
      await pumpRouter(tester, transcripts: true);

      for (final path in [
        '/stories/nobody/words',
        '/stories/%3Cscript%3E/words',
        "/stories/s';drop table stories;--/words",
        '/stories/${'a' * 5000}/words',
        '/stories/s-om-ali%00/words',
      ]) {
        appRouter.go(path);
        await tester.pumpAndSettle();
        expect(find.byType(TranscriptPage), findsOneWidget, reason: path);
        expect(find.textContaining('Shubra'), findsNothing, reason: path);
        expect(tester.takeException(), isNull, reason: path);
      }

      appRouter.go('/stories/s-om-ali/words?at=-1&redirect=//evil.example.com');
      await tester.pumpAndSettle();
      expect(find.textContaining('Shubra'), findsOneWidget);
      appRouter.go('/stories/s-om-ali/words/..%2F..%2Faccount');
      await tester.pumpAndSettle();
      expect(find.byType(NotFoundPage), findsOneWidget);
    });

    testWidgets('flag off: opens the story instead', (tester) async {
      Auth.user.value = const AppUser(id: 'demo-user');
      await pumpRouter(tester);
      appRouter.go('/stories/s-om-ali/words');
      await tester.pumpAndSettle();
      expect(find.byType(StoryPage), findsOneWidget);
      expect(find.byType(TranscriptPage), findsNothing);
    });

    testWidgets('signed out: asks to sign in', (tester) async {
      await pumpRouter(tester, transcripts: true);
      appRouter.go('/stories/s-om-ali/words');
      await tester.pumpAndSettle();
      expect(find.byType(SignInPage), findsOneWidget);
    });

    testWidgets('elder mode sends it to the elder home', (tester) async {
      Auth.user.value = const AppUser(id: 'demo-user');
      ElderMode.active.value = true;
      await settings.save(const AppSettings(elderPersonId: 'p-sitto'));
      await pumpRouter(tester, transcripts: true);
      appRouter.go('/stories/s-om-ali/words');
      await tester.pumpAndSettle();
      expect(find.byType(ElderHomePage), findsOneWidget);
      expect(find.byType(TranscriptPage), findsNothing);
    });
  });
}
