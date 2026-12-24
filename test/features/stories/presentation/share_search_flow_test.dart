import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/app_shell.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/router/app_router.dart';
import 'package:family_stories/features/family/data/demo_family_repository.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/presentation/family_screens.dart';
import 'package:family_stories/features/family/presentation/invite_page.dart';
import 'package:family_stories/features/memories/data/memories_flag.dart';
import 'package:family_stories/features/recording/data/memory_draft_store.dart';
import 'package:family_stories/features/settings/data/settings_repository.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/demo_story_repository.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/share_search_flag.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_providers.dart';
import 'package:family_stories/features/stories/presentation/share_suggestion_card.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/features/stories/presentation/story_search_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../integration_test/helpers/demo.dart';
import '../../../helpers/elder.dart';

/// The demo family, where Nour can join while the app is open.
class _Family extends DemoFamilyRepository {
  bool joined = false;

  @override
  Future<Result<List<FamilyMember>>> listMembers(String spaceId) async =>
      Success([
        const FamilyMember(
          id: 'm1',
          userId: 'demo-user',
          displayName: 'Me',
          role: 'owner',
          personId: 'p-me',
        ),
        if (joined)
          const FamilyMember(
            id: 'm3',
            userId: 'demo-nour',
            displayName: 'Nour (sample)',
            role: 'member',
          ),
      ]);
}

void main() {
  // Spec 16, in demo mode: invite someone to hear a private story, share it
  // once they join, then find it by the person who told it. With the real
  // router: opening a person from search must not build a second tab shell.
  testWidgets('invite, share with the newcomer, then search', (tester) async {
    await restoringErrorHandlers(() async {
      final family = _Family();
      final stories = DemoStoryRepository();
      final demo = (await stories.getStory('s-om-ali').unwrap())!;
      await stories.updateStory(
        demo.copyWith(visibility: StoryVisibility.private),
      );
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsRepository(
        await SharedPreferences.getInstance(),
      );
      tester.view
        ..physicalSize = const Size(1125, 2436)
        ..devicePixelRatio = 3;
      appRouter.go('/stories');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            draftStoreProvider.overrideWithValue(MemoryDraftStore()),
            settingsRepositoryProvider.overrideWithValue(settings),
            audioEngineProvider.overrideWithValue(ElderEngine()),
            homeV2EnabledProvider.overrideWith((ref) async => true),
            shareAndSearchEnabledProvider.overrideWith((ref) async => true),
            memoriesEnabledProvider.overrideWith((ref) async => false),
            remoteStoryRepositoryProvider.overrideWithValue(stories),
            remoteFamilyRepositoryProvider.overrideWithValue(family),
          ],
          child: Consumer(
            builder: (context, ref, _) =>
                AppShell(settings: ref.watch(settingsControllerProvider)),
          ),
        ),
      );
      // Not pumpAndSettle: the record button breathes for ever.
      Future<void> settle() async {
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      Future<void> tap(Finder finder) async {
        await tester.tap(finder);
        await settle();
      }

      await settle();
      for (final key in [
        'onboarding_next',
        'onboarding_skip',
        'consent_deny',
      ]) {
        final button = find.byKey(Key(key));
        if (button.evaluate().isNotEmpty) await tap(button);
      }
      expect(find.byKey(const Key('card_audience_onlyMe')), findsOneWidget);
      await beat(tester, 1500);

      await tap(find.byKey(const Key('card_more')).first);
      await beat(tester);
      await tap(find.text('Invite someone to hear this'));
      expect(find.byType(InvitePage), findsOneWidget);
      await beat(tester, 1500);
      await tester.pageBack();
      await settle();

      // Nour joins.
      family.joined = true;
      ProviderScope.containerOf(
        tester.element(find.byType(AppShell)),
      ).invalidate(membersProvider);
      await settle();
      expect(find.byType(ShareSuggestionCard), findsOneWidget);
      await beat(tester, 1500);

      await tap(find.byKey(const Key('share_suggestion_share')));
      expect(find.byType(ShareSuggestionCard), findsNothing);
      expect(
        find.byKey(const Key('card_audience_selectedPeople')),
        findsOneWidget,
      );
      await beat(tester, 1500);

      await tap(find.byKey(const Key('home_search_field')));
      expect(find.byType(StorySearchPage), findsOneWidget);
      await tester.enterText(find.byKey(const Key('search_field')), 'sitto');
      await settle();
      expect(find.byKey(const Key('search_person_p-sitto')), findsOneWidget);
      await beat(tester, 1500);

      await tap(find.byKey(const Key('search_person_p-sitto')));
      expect(find.byType(StorySearchPage), findsNothing);
      expect(find.byType(PersonDetailScreen), findsOneWidget);
      await beat(tester, 1500);
      expect(tester.takeException(), isNull);
    });
  });
}
