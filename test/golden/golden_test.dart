@Tags(['golden'])
library;

import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/core/update/app_version.dart';
import 'package:family_stories/core/update/update_dialog.dart';
import 'package:family_stories/core/update/update_info.dart';
import 'package:family_stories/features/auth/presentation/sign_in_view.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/presentation/people_members_view.dart';
import 'package:family_stories/features/onboarding/presentation/onboarding_page.dart';
import 'package:family_stories/features/prompts/presentation/prompts_providers.dart';
import 'package:family_stories/features/recording/data/memory_draft_store.dart';
import 'package:family_stories/features/settings/data/app_settings.dart';
import 'package:family_stories/features/settings/presentation/settings_view.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_providers.dart';
import 'package:family_stories/features/stories/presentation/story_feed_page.dart';
import 'package:family_stories/features/stories/presentation/story_search_view.dart';
import 'package:family_stories/features/stories/presentation/story_view.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../helpers/pump_app.dart';
import '../helpers/search_card.dart';

Widget _story({
  required bool creator,
  PlayerState player = const PlayerState(),
}) => withReducedMotion(
  StoryView(
    story: Story(
      id: 's1',
      spaceId: 'sp',
      title: 'The first Om Ali',
      description: 'Sitto remembers the first pan.',
      topic: 'ramadan_eid_traditions',
      approxDateLabel: 'Ramadan, late 1950s',
      visibility: creator ? StoryVisibility.selected : StoryVisibility.family,
      recipientUserIds: const ['a', 'b', 'c'],
      audioPath: 'a/b.wav',
      durationSeconds: 154,
      createdBy: 'me',
      createdAt: DateTime(2026),
    ),
    player: player,
    narratorName: 'Sitto',
    recordedBy: 'Recorded by Mona',
    isCreator: creator,
    visibilityNote: creator
        ? '3 people can hear this: Mama, Omar, Nour'
        : 'The whole family can hear this (8 people)',
    kept: creator,
    onKeep: () {},
    resumeFrom: creator ? null : const Duration(seconds: 90),
    onContinue: () {},
    onWords: () {},
    onReport: creator ? null : () {},
    onSkip: (_) {},
    onToggle: () {},
    onSeek: (_) {},
    onSpeed: () {},
    onMenu: (_) {},
  ),
);

/// Every main screen in light and dark, left-to-right (English) and
/// right-to-left (Arabic), on the 375×812 design frame. A change that
/// moves, recolours or mirrors something shows up as a failing golden:
/// look at `test/golden/failures/`, and if the change is intended run
///
///   flutter test --update-goldens test/golden
///
/// and commit the new PNGs in `test/golden/goldens/`. Add a screen to
/// [screens] when you add one to the app.
final Map<String, Widget Function()> screens = {
  'select_choice': () => const _SelectDemo(),
  'home': () => const _DemoScope(child: StoryFeedPage()),
  // Spec 22a: the creator's page while it plays.
  'story': () => _story(
    player: const PlayerState(
      storyId: 's1',
      status: PlayerStatus.playing,
      position: Duration(seconds: 65),
      duration: Duration(seconds: 154),
    ),
    creator: true,
  ),
  // A listener who stopped part way the last time.
  'story_listener': () => _story(creator: false),
  'search': () => StorySearchView(
    controller: TextEditingController(text: 'om ali'),
    query: 'om ali',
    results: AsyncData([_searchStory]),
    storyCard: searchCard(names: const {'sitto': 'Sitto'}),
    onChanged: (_) {},
    onClear: () {},
  ),
  'search_empty': () => StorySearchView(
    controller: TextEditingController(),
    query: '',
    results: const AsyncData([]),
    storyCard: searchCard(),
    onChanged: (_) {},
    onClear: () {},
  ),
  'settings': () => SettingsView(
    settings: const AppSettings(),
    onLocaleChanged: (_) {},
    onThemeModeChanged: (_) {},
    onOpenPrivacy: () {},
    onOpenTerms: () {},
    onOpenLicenses: () {},
  ),
  'people_members': () => PeopleMembersView(
    storyCounts: const {'p1': 23},
    members: const AsyncData([
      FamilyMember(
        id: 'm1',
        userId: 'u1',
        displayName: 'Mohamed',
        role: 'owner',
      ),
      FamilyMember(
        id: 'm2',
        userId: 'u2',
        displayName: 'Salma',
        role: 'member',
      ),
    ]),
    persons: const AsyncData([
      Person(
        id: 'p1',
        spaceId: 'sp',
        fullName: 'Sitto Fatma',
        createdBy: 'u1',
        approxBirthDate: '1950',
      ),
      Person(id: 'p2', spaceId: 'sp', fullName: 'Ahmed', createdBy: 'u1'),
    ]),
    myUserId: 'u1',
    onInvite: () {},
    onAddPerson: () {},
    onOpenPerson: (_) {},
    onRemoveMember: (_) {},
    onRetry: () {},
  ),
  'update_optional': () => _SheetHost(info: _update(UpdateType.optional)),
  'update_force': () => ForcedUpdatePage(info: _update(UpdateType.force)),
  'sign_in': () => SignInView(
    onSubmit: (_, _, _) {},
    onForgotPassword: (_) {},
    onSendLink: (_) {},
  ),
  'onboarding': () => const ProviderScope(child: OnboardingPage()),
};

final Story _searchStory = Story(
  id: 's1',
  spaceId: 'sp',
  title: 'The first Om Ali',
  topic: 'ramadan_eid_traditions',
  approxDateLabel: 'Ramadan, late 1950s',
  visibility: StoryVisibility.family,
  audioPath: 'a/b.wav',
  durationSeconds: 154,
  createdBy: 'me',
  createdAt: DateTime(2026),
  narratorIds: const ['sitto'],
);

UpdateInfo _update(UpdateType type) => UpdateInfo(
  type: type,
  current: const AppVersion(1, 0, 0),
  config: const VersionConfig(
    latest: AppVersion(1, 1, 0),
    minSupported: AppVersion(1, 0, 0),
    storeUrl: 'https://example.com',
    changelogEn: '- Faster search\n- Dark mode fixes',
    changelogAr: '- بحث أسرع\n- إصلاحات الوضع الداكن',
  ),
);

/// Demo repositories and an in-memory draft store for standalone renders.
class _DemoScope extends StatelessWidget {
  const _DemoScope({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: [
      // The previous Home (`home_v2` off); the new
      // one has its own tests.
      homeV2EnabledProvider.overrideWith((_) async => false),

      // The question of the week follows the calendar; goldens don't.
      promptsClockProvider.overrideWithValue(() => DateTime(2026, 12, 6)),
      draftStoreProvider.overrideWithValue(MemoryDraftStore()),
    ],
    child: child,
  );
}

/// Opens the optional-update sheet over the home screen, as the app does.
class _SheetHost extends StatefulWidget {
  const _SheetHost({required this.info});

  final UpdateInfo info;

  @override
  State<_SheetHost> createState() => _SheetHostState();
}

class _SheetHostState extends State<_SheetHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(showUpdateDialog(context, widget.info)),
    );
  }

  @override
  Widget build(BuildContext context) =>
      const _DemoScope(child: StoryFeedPage());
}

void main() {
  setUp(() async {
    await loadAppFonts();
    PackageInfo.setMockInitialValues(
      appName: 'app',
      packageName: 'com.example.app',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
  });

  for (final MapEntry(key: name, value: build) in screens.entries) {
    for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
      for (final locale in const ['en', 'ar']) {
        final variant = '${name}_${mode.name}_$locale';
        testWidgets(variant, (tester) async {
          tester.view
            ..physicalSize = const Size(375, 812) * 2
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
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  home: build(),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('goldens/$variant.png'),
          );
        });
      }
    }
  }
}

class _SelectDemo extends StatelessWidget {
  const _SelectDemo();

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Select',
      body: ListView(
        padding: EdgeInsets.all(AppDimens.lg),
        children: [
          AppSelectField<int>(
            label: 'Relationship',
            value: 1,
            options: const [
              AppOption(value: 0, label: 'Parent'),
              AppOption(value: 1, label: 'Sibling'),
            ],
            onChanged: (_) {},
          ),
          SizedBox(height: AppDimens.lg),
          AppChoiceList<int>(
            label: 'Who can see',
            value: 0,
            onChanged: (_) {},
            options: const [
              AppOption(value: 0, label: 'Only me', subtitle: 'Private'),
              AppOption(value: 1, label: 'Family', subtitle: 'Everyone'),
            ],
          ),
        ],
      ),
    );
  }
}
