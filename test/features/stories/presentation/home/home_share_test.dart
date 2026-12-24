import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/core/ui/visibility_picker.dart' as ui;
import 'package:family_stories/features/family/data/demo_family_repository.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/demo_story_repository.dart';
import 'package:family_stories/features/stories/data/last_visit_store.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/pending_invite_store.dart';
import 'package:family_stories/features/stories/data/share_search_flag.dart';
import 'package:family_stories/features/stories/domain/pending_invite.dart';
import 'package:family_stories/features/stories/presentation/home/home_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_providers.dart';
import 'package:family_stories/features/stories/presentation/share_suggestion_card.dart';
import 'package:family_stories/features/stories/presentation/story_feed_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../helpers/pump_app.dart';

class _Family extends DemoFamilyRepository {
  @override
  Future<Result<List<FamilyMember>>> listMembers(String spaceId) async =>
      const Success([
        FamilyMember(
          id: 'm1',
          userId: 'demo-user',
          displayName: 'Me',
          role: 'owner',
        ),
        FamilyMember(
          id: 'm3',
          userId: 'nour',
          displayName: 'Nour',
          role: 'member',
        ),
      ]);
}

void main() {
  late SharedPreferences prefs;
  late DemoStoryRepository stories;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    stories = DemoStoryRepository();
    final story = (await stories.getStory('s-om-ali').unwrap())!;
    await stories.updateStory(
      story.copyWith(visibility: StoryVisibility.private),
    );
  });

  Future<void> pumpHome(WidgetTester t, {bool care = true}) async {
    await t.pumpApp(
      withReducedMotion(
        ProviderScope(
          overrides: [
            homeV2EnabledProvider.overrideWith((_) async => true),
            shareAndSearchEnabledProvider.overrideWith((_) async => care),
            lastVisitStoreProvider.overrideWith((_) => LastVisitStore(prefs)),
            homeClockProvider.overrideWithValue(() => DateTime(2026, 12, 6)),
            remoteStoryRepositoryProvider.overrideWithValue(stories),
            remoteFamilyRepositoryProvider.overrideWithValue(_Family()),
          ],
          child: const StoryFeedPage(),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> remember() => PendingInviteStore().write([
    PendingInvite(
      storyId: 's-om-ali',
      spaceId: 'demo-space',
      createdAt: DateTime.utc(2026, 12),
      invitedAt: DateTime.utc(2026, 12),
      knownUserIds: const {'demo-user'},
    ),
  ]);

  testWidgets('a joiner gets a card; Share adds them and it goes', (t) async {
    await remember();
    await pumpHome(t);
    expect(find.byType(ShareSuggestionCard), findsOneWidget);
    expect(find.textContaining('Nour joined'), findsOneWidget);
    await t.expectAccessible();

    await t.tap(find.byKey(const Key('share_suggestion_share')));
    await t.pumpAndSettle();

    final story = (await stories.getStory('s-om-ali').unwrap())!;
    expect(story.recipientUserIds, ['nour']);
    expect(find.byType(ShareSuggestionCard), findsNothing);
  });

  testWidgets('Not now removes the card for good', (t) async {
    await remember();
    await pumpHome(t);

    await t.tap(find.byKey(const Key('share_suggestion_dismiss')));
    await t.pumpAndSettle();

    expect(find.byType(ShareSuggestionCard), findsNothing);
    expect(
      (await PendingInviteStore().read()).single.knownUserIds,
      contains('nour'),
    );
  });

  testWidgets('the creator can invite someone to hear a story', (t) async {
    await pumpHome(t);
    await t.tap(find.byKey(const Key('card_more')).first);
    await t.pumpAndSettle();

    expect(find.text(l10nEn.storyMenuInviteToHear), findsOneWidget);
  });

  testWidgets('a family story has no invite: a newcomer would not hear it', (
    t,
  ) async {
    for (final story in await stories.listStories('demo-space').unwrap()) {
      await stories.updateStory(
        story.copyWith(visibility: StoryVisibility.family),
      );
    }
    await pumpHome(t);
    await t.tap(find.byKey(const Key('card_more')).first);
    await t.pumpAndSettle();

    expect(find.text(l10nEn.storyMenuWhoCanListen), findsOneWidget);
    expect(find.text(l10nEn.storyMenuInviteToHear), findsNothing);
  });

  testWidgets('flag off: no card, icon or menu item', (t) async {
    await remember();
    await pumpHome(t, care: false);
    expect(find.byType(ShareSuggestionCard), findsNothing);
    expect(find.byKey(const Key('card_audience_onlyMe')), findsNothing);

    await t.tap(find.byKey(const Key('card_more')).first);
    await t.pumpAndSettle();
    expect(find.text(l10nEn.storyMenuInviteToHear), findsNothing);
  });

  testWidgets('the icon marks my cards only', (t) async {
    await pumpHome(t);
    expect(find.byKey(const Key('card_audience_onlyMe')), findsOneWidget);

    final story = (await stories.getStory('s-om-ali').unwrap())!;
    await stories.updateStory(
      Story(
        id: story.id,
        spaceId: story.spaceId,
        title: story.title,
        visibility: story.visibility,
        audioPath: story.audioPath,
        durationSeconds: story.durationSeconds,
        createdBy: 'nour',
        createdAt: story.createdAt,
      ),
    );
    await t.pumpWidget(const SizedBox());
    await pumpHome(t);

    expect(find.text(story.title), findsOneWidget);
    expect(find.byKey(const Key('card_audience_onlyMe')), findsNothing);
    await t.tap(find.byKey(const Key('card_more')).first);
    await t.pumpAndSettle();
    expect(find.text(l10nEn.storyMenuInviteToHear), findsNothing);
  });

  for (final (visibility, label) in [
    (ui.StoryVisibility.onlyMe, 'Only you can hear this'),
    (ui.StoryVisibility.selectedPeople, 'Chosen people can hear this'),
    (ui.StoryVisibility.wholeFamily, 'The whole family can hear this'),
  ]) {
    testWidgets('audience ${visibility.name}: icon and card label', (t) async {
      final handle = t.ensureSemantics();
      Widget card(double scale) => Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: true,
          ),
          child: Scaffold(
            body: SingleChildScrollView(
              child: SizedBox(
                width: 260,
                child: HomeStoryCard(
                  title: 'T',
                  narratorName: 'Sitto Fatma',
                  subtitle: 'A very long time label that has to be cut off',
                  durationSeconds: 60,
                  heights: const [0.5],
                  people: const [],
                  audience: visibility,
                  onPlay: () {},
                  onOpen: () {},
                  onMore: () {},
                  onLongPress: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpApp(card(2));
      expect(t.takeException(), isNull);
      expect(
        find.byKey(Key('card_audience_${visibility.name}')),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp(label)), findsOneWidget);
      expect(t.getSemantics(find.text('Sitto Fatma')).label, contains(label));
      handle.dispose();
    });
  }
}
