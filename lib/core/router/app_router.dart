import 'dart:async';

import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/core/router/app_redirect.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/router/not_found_page.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/auth/presentation/account_page.dart';
import 'package:family_stories/features/auth/presentation/new_password_page.dart';
import 'package:family_stories/features/auth/presentation/sign_in_page.dart';
import 'package:family_stories/features/elder/presentation/elder_home_page.dart';
import 'package:family_stories/features/elder/presentation/elder_listen_page.dart';
import 'package:family_stories/features/elder/presentation/elder_record_page.dart';
import 'package:family_stories/features/export/data/export_flag.dart';
import 'package:family_stories/features/export/presentation/export_page.dart';
import 'package:family_stories/features/family/data/pending_join.dart';
import 'package:family_stories/features/family/presentation/family_screens.dart';
import 'package:family_stories/features/family/presentation/family_tab_page.dart';
import 'package:family_stories/features/family/presentation/invite_screen.dart';
import 'package:family_stories/features/family/presentation/join_entry_screen.dart';
import 'package:family_stories/features/family/presentation/join_screen.dart';
import 'package:family_stories/features/memories/data/memories_flag.dart';
import 'package:family_stories/features/memories/domain/memory_link.dart';
import 'package:family_stories/features/memories/presentation/memory_route_page.dart';
import 'package:family_stories/features/memories/presentation/reminders_page.dart';
import 'package:family_stories/features/onboarding/presentation/onboarding_page.dart';
import 'package:family_stories/features/prompts/presentation/prompts_page.dart';
import 'package:family_stories/features/recording/presentation/continue_recording_screen.dart';
import 'package:family_stories/features/recording/presentation/record_page.dart';
import 'package:family_stories/features/recording/presentation/save_story_page.dart';
import 'package:family_stories/features/settings/presentation/settings_page.dart';
import 'package:family_stories/features/settings/presentation/storage_page.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_providers.dart';
import 'package:family_stories/features/stories/presentation/mini_player.dart';
import 'package:family_stories/features/stories/presentation/story_feed_page.dart';
import 'package:family_stories/features/stories/presentation/story_page.dart';
import 'package:family_stories/features/stories/presentation/story_search_page.dart';
import 'package:family_stories/features/transcripts/data/transcripts_flag.dart';
import 'package:family_stories/features/transcripts/presentation/transcript_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Root navigator, used to show app-wide dialogs (e.g. the update sheet).
final rootNavigatorKey = GlobalKey<NavigatorState>();

/// The app's router. Deep links are handled by go_router automatically.
final appRouter = GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: AppRoutes.stories,
  // Root navigator only. A tab (StatefulShellBranch) needs its own
  // `observers` to be tracked, as Settings has.
  observers: [
    ...Monitoring.navigatorObservers,
    ...Analytics.navigatorObservers,
  ],
  // App-wide redirects (core/router/app_redirect.dart): first-launch
  // onboarding, signed-in-only paths.
  refreshListenable: redirectChanges,
  redirect: (context, state) => appRedirect(state.uri),
  // Every route has a `name`: it is the screen name in analytics ($screen)
  // and monitoring. Without one a nested route reports only its own path
  // piece (e.g. ':storyId'). Names are stable; never put ids in them.
  routes: [
    GoRoute(
      path: '/',
      name: 'root',
      redirect: (context, state) => AppRoutes.stories,
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) =>
          HomeShell(shell: shell, location: state.uri.path),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.stories,
              name: 'stories',
              builder: (context, state) => const StoryFeedPage(),
              routes: [
                // Before ':id' so "search" is never read as a story id.
                // Full screen over the tab bar.
                GoRoute(
                  path: 'search',
                  name: 'story_search',
                  parentNavigatorKey: rootNavigatorKey,
                  builder: (context, state) => const StorySearchPage(),
                ),
                GoRoute(
                  path: ':id',
                  name: 'story_detail',
                  // Full screen, no tab bar (StoryDetail artboard).
                  parentNavigatorKey: rootNavigatorKey,
                  builder: (context, state) =>
                      StoryPage(storyId: state.pathParameters['id']!),
                  routes: [
                    GoRoute(
                      path: 'words',
                      name: 'story_words',
                      parentNavigatorKey: rootNavigatorKey,
                      // Only with the `transcripts` flag (spec 10).
                      redirect: (context, state) async =>
                          await ProviderScope.containerOf(
                            context,
                          ).read(transcriptsEnabledProvider.future)
                          ? null
                          : AppRoutes.storyDetail(state.pathParameters['id']!),
                      builder: (context, state) =>
                          TranscriptPage(storyId: state.pathParameters['id']!),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.record,
              name: 'record',
              builder: (context, state) => RecordPage(
                topic: state.uri.queryParameters['topic'],
                promptId: state.uri.queryParameters['prompt'],
                // A memory of someone who passed (spec 09); ignored unless
                // it names one of this family's remembered people.
                about: state.uri.queryParameters['about'],
              ),
              routes: [
                GoRoute(
                  path: 'continue',
                  name: 'record_continue',
                  // Over the tab bar and whatever is open (also on launch).
                  parentNavigatorKey: rootNavigatorKey,
                  builder: (context, state) => const ContinueRecordingScreen(),
                ),
                GoRoute(
                  path: 'new-story/:draftId',
                  name: 'record_new_story',
                  builder: (context, state) =>
                      SaveStoryPage(draftId: state.pathParameters['draftId']!),
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.family,
              name: 'family',
              builder: (context, state) => const FamilyTabPage(),
              routes: [
                GoRoute(
                  path: 'manage',
                  name: 'family_manage',
                  builder: (context, state) => const FamilyHomeScreen(),
                ),
                GoRoute(
                  path: 'invite',
                  name: 'invite',
                  builder: (context, state) => InviteScreen(
                    from: state.uri.queryParameters['from'] ?? 'unknown',
                  ),
                ),
                GoRoute(
                  path: 'people/:id',
                  name: 'person_detail',
                  builder: (context, state) => PersonDetailScreen(
                    personId: state.pathParameters['id']!,
                    // Only the exact value counts: the details of someone
                    // who passed (spec 09) instead of their page.
                    details: state.uri.queryParameters['view'] == 'details',
                  ),
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          // Settings was tracked by the root navigator before it became a
          // tab; new instances, as an observer serves one navigator.
          observers: [
            ...Monitoring.navigatorObservers,
            ...Analytics.navigatorObservers,
          ],
          routes: [
            GoRoute(
              path: AppRoutes.settings,
              name: 'settings',
              builder: (context, state) => const SettingsPage(),
              routes: [
                GoRoute(
                  path: 'storage',
                  name: 'settings_storage',
                  // Only while stories are on the phone (flag `audio_cache`).
                  redirect: (context, state) =>
                      ProviderScope.containerOf(
                            context,
                          ).read(audioLibraryProvider) ==
                          null
                      ? AppRoutes.settings
                      : null,
                  builder: (context, state) => const StoragePage(),
                ),
                GoRoute(
                  path: 'export',
                  name: 'settings_export',
                  // Only with the `export_archive` flag (spec 18).
                  redirect: (context, state) async =>
                      await ProviderScope.containerOf(
                        context,
                      ).read(exportArchiveEnabledProvider.future)
                      ? null
                      : AppRoutes.settings,
                  builder: (context, state) => const ExportPage(),
                ),
                GoRoute(
                  path: 'reminders',
                  name: 'settings_reminders',
                  // Only with the `memories` flag (spec 15).
                  redirect: (context, state) async =>
                      await ProviderScope.containerOf(
                        context,
                      ).read(memoriesEnabledProvider.future)
                      ? null
                      : AppRoutes.settings,
                  builder: (context, state) => const RemindersPage(),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
    // "Paste your invite" (spec 16); only with the `join_links` flag.
    GoRoute(
      path: AppRoutes.join,
      name: 'join_entry',
      redirect: (context, state) => PendingJoin.enabled
          ? switch (PendingJoin.code) {
              final code? => AppRoutes.joinWith(code),
              null => null,
            }
          : AppRoutes.home,
      builder: (context, state) => const JoinEntryScreen(),
    ),
    GoRoute(
      path: '${AppRoutes.join}/:code',
      name: 'join_family',
      builder: (context, state) => JoinScreen(
        rawCode: state.pathParameters['code'] ?? '',
        via: state.uri.queryParameters['via'],
      ),
    ),
    GoRoute(
      path: '${AppRoutes.joinShort}/:code',
      name: 'join_short',
      builder: (context, state) =>
          JoinScreen(rawCode: state.pathParameters['code'] ?? ''),
    ),
    // Elder mode (spec 08): no tab bar, two big buttons.
    GoRoute(
      path: AppRoutes.elderHome,
      name: 'elder_home',
      builder: (context, state) => const ElderHomePage(),
      routes: [
        GoRoute(
          path: 'listen',
          name: 'elder_listen',
          builder: (context, state) => const ElderListenPage(),
        ),
        GoRoute(
          path: 'record',
          name: 'elder_record',
          builder: (context, state) => const ElderRecordPage(),
        ),
      ],
    ),
    GoRoute(
      path: AppRoutes.prompts,
      name: 'prompts',
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) =>
          PromptsPage(from: state.uri.queryParameters['from']),
    ),
    // A memory's address (spec 15). Strictly checked: anything else, or a
    // memory this member can't open, ends on Home.
    GoRoute(
      path: '${AppRoutes.memories}/:kind/:id',
      name: 'memory',
      redirect: (context, state) =>
          memoryLink(
                    state.pathParameters['kind'],
                    state.pathParameters['id'],
                  ) ==
                  null ||
              ProviderScope.containerOf(
                    context,
                  ).read(memoriesEnabledProvider).value ==
                  false
          ? AppRoutes.home
          : null,
      builder: (context, state) => MemoryRoutePage(
        link: memoryLink(
          state.pathParameters['kind'],
          state.pathParameters['id'],
        )!,
      ),
    ),
    GoRoute(
      path: AppRoutes.signIn,
      name: 'sign_in',
      builder: (context, state) => SignInPage(
        inviteOpen: state.uri.queryParameters['from'] == AppRoutes.join,
      ),
    ),
    GoRoute(
      path: AppRoutes.account,
      name: 'account',
      builder: (context, state) => const AccountPage(),
    ),
    GoRoute(
      path: AppRoutes.newPassword,
      name: 'new_password',
      builder: (context, state) => const NewPasswordPage(),
    ),
    GoRoute(
      path: AppRoutes.welcome,
      name: 'welcome',
      builder: (context, state) => const OnboardingPage(),
    ),
  ],
  errorBuilder: (context, state) => const NotFoundPage(),
);

/// The main tabs: stories, record, family and settings. The old bar shows
/// the first three; on Settings it highlights none. A mini player sits above
/// the tab bar while a story plays and its page is not the one on screen.
/// With the `home_v2` flag on the bar is the floating glass capsule with the
/// round Record button (spec 11) and the mini player is a full-width glass
/// capsule above it, hidden while the playing story's card is on Home's
/// screen, and on Record unless something is playing.
class HomeShell extends ConsumerWidget {
  const HomeShell({required this.shell, this.location = '', super.key});

  final StatefulNavigationShell shell;

  /// The current route path, to know whether the playing story is open.
  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.watch(audioPlayerControllerProvider);
    final storyId = player.storyId;
    final showMini = shouldShowMiniPlayer(storyId: storyId, location: location);
    final v2 = ref.watch(homeV2EnabledProvider).value ?? false;
    if (v2) return _floating(context, ref, player, showMini);
    return Scaffold(
      body: shell,
      // AppTabBar (design foundation): frosted bar, raised terracotta
      // record circle. Tapping the current tab pops to its root.
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showMini && storyId != null)
            MiniPlayer(
              title: player.title ?? '',
              isPlaying: player.isPlaying,
              isLoading: player.status == PlayerStatus.loading,
              progress: player.progress,
              onToggle: () => unawaited(
                ref.read(audioPlayerControllerProvider.notifier).toggle(),
              ),
              onOpen: () => context.go(AppRoutes.storyDetail(storyId)),
            ),
          AppTabBar(
            currentIndex: shell.currentIndex,
            onTap: (i) =>
                shell.goBranch(i, initialLocation: i == shell.currentIndex),
          ),
        ],
      ),
    );
  }

  Widget _floating(
    BuildContext context,
    WidgetRef ref,
    PlayerState player,
    bool showMini,
  ) {
    final storyId = player.storyId;
    final index = shell.currentIndex;
    // Home reads the tab to save its "last visit" when another one opens.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) ref.read(currentTabProvider.notifier).set(index);
    });
    final cardVisible = ref.watch(playingCardVisibleProvider);
    // On Record a paused player only takes room from the record button.
    final mini =
        showMini &&
        storyId != null &&
        !(index == 0 && cardVisible) &&
        !(index == 1 && !player.isPlaying);
    return Scaffold(
      extendBody: true,
      body: shell,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (mini)
            Padding(
              padding: EdgeInsetsDirectional.only(
                start: AppDimens.floatingBarSide,
                end: AppDimens.floatingBarSide,
                // Clear of the Record button's ring.
                bottom: AppDimens.md,
              ),
              child: MiniPlayer(
                glass: true,
                title: player.title ?? '',
                isPlaying: player.isPlaying,
                isLoading: player.status == PlayerStatus.loading,
                progress: player.progress,
                onToggle: () => unawaited(
                  ref.read(audioPlayerControllerProvider.notifier).toggle(),
                ),
                onOpen: () => context.go(AppRoutes.storyDetail(storyId)),
              ),
            ),
          AppFloatingTabBar(
            selected: switch (index) {
              0 => FloatingTab.stories,
              2 => FloatingTab.family,
              3 => FloatingTab.settings,
              _ => null,
            },
            onTab: (tab) => switch (tab) {
              FloatingTab.stories => shell.goBranch(
                0,
                initialLocation: index == 0,
              ),
              FloatingTab.family => shell.goBranch(
                2,
                initialLocation: index == 2,
              ),
              FloatingTab.settings => shell.goBranch(
                3,
                initialLocation: index == 3,
              ),
            },
            onRecord: () => shell.goBranch(1, initialLocation: index == 1),
          ),
        ],
      ),
    );
  }
}
