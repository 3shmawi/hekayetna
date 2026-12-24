import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/family/data/demo_family_repository.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/demo_story_repository.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/pending_invite_store.dart';
import 'package:family_stories/features/stories/data/recent_searches_store.dart';
import 'package:family_stories/features/stories/domain/pending_invite.dart';
import 'package:family_stories/features/stories/presentation/share_search_privacy.dart';
import 'package:family_stories/features/stories/presentation/share_suggestion_card.dart';
import 'package:family_stories/features/stories/presentation/share_suggestion_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/pump_app.dart';

class _Stories extends DemoStoryRepository {
  bool fail = false;
  final updates = <Story>[];

  @override
  Future<Result<Story?>> getStory(String storyId) async =>
      fail ? const Failed(NetworkFailure()) : await super.getStory(storyId);

  @override
  Future<Result<Story>> updateStory(Story story) async {
    updates.add(story);
    return await super.updateStory(story);
  }
}

class _Family extends DemoFamilyRepository {
  List<FamilyMember> members = const [
    FamilyMember(
      id: 'm1',
      userId: 'demo-user',
      displayName: 'Me',
      role: 'owner',
    ),
    FamilyMember(id: 'm2', userId: 'old', displayName: 'Sami', role: 'member'),
    FamilyMember(id: 'm3', userId: 'nour', displayName: 'Nour', role: 'member'),
  ];

  @override
  Future<Result<List<FamilyMember>>> listMembers(String spaceId) async =>
      Success(members);
}

const _nour = FamilyMember(
  id: 'm3',
  userId: 'nour',
  displayName: 'Nour',
  role: 'member',
);

void main() {
  late _Stories stories;
  late _Family family;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    stories = _Stories();
    family = _Family();
    container = ProviderContainer(
      overrides: [
        remoteStoryRepositoryProvider.overrideWithValue(stories),
        remoteFamilyRepositoryProvider.overrideWithValue(family),
      ],
    );
    addTearDown(container.dispose);
    final at = DateTime.now().toUtc();
    await PendingInviteStore().write([
      PendingInvite(
        storyId: 's-om-ali',
        spaceId: 'demo-space',
        createdAt: at,
        invitedAt: at,
        knownUserIds: const {'demo-user', 'old'},
      ),
    ]);
  });

  Future<ShareSuggestion> suggestion(
    StoryVisibility visibility, [
    List<String> recipients = const [],
  ]) async {
    final story = (await stories.getStory('s-om-ali').unwrap())!.copyWith(
      visibility: visibility,
      recipientUserIds: recipients,
    );
    await stories.updateStory(story);
    stories.updates.clear();
    return ShareSuggestion(story: story, member: _nour);
  }

  Future<bool> share(ShareSuggestion s) =>
      container.read(pendingInvitesProvider.notifier).share(s);

  Future<Set<String>> known() async =>
      (await PendingInviteStore().read()).single.knownUserIds;

  group('share', () {
    test('selected: adds the person and keeps everyone else', () async {
      final s = await suggestion(StoryVisibility.selected, ['old']);

      final done = await share(s);

      expect(done, isTrue);
      expect(stories.updates.single.visibility, StoryVisibility.selected);
      expect(stories.updates.single.recipientUserIds, ['old', 'nour']);
      expect(await known(), contains('nour'));
    });

    test('reads the list fresh, not from the suggestion', () async {
      final stale = await suggestion(StoryVisibility.selected);
      await suggestion(StoryVisibility.selected, ['old']);

      await share(stale);

      expect(stories.updates.single.recipientUserIds, ['old', 'nour']);
    });

    test('private becomes selected with that one person', () async {
      final s = await suggestion(StoryVisibility.private, ['old']);

      await share(s);

      expect(stories.updates.single.visibility, StoryVisibility.selected);
      expect(stories.updates.single.recipientUserIds, ['nour']);
    });

    test('a family story is never changed', () async {
      final s = await suggestion(StoryVisibility.family);

      expect(await share(s), isTrue);
      expect(stories.updates, isEmpty);
    });

    test(
      'offline or a member who left: fails and keeps the question',
      () async {
        final s = await suggestion(StoryVisibility.private);
        stories.fail = true;
        expect(await share(s), isFalse);

        stories.fail = false;
        family.members = family.members.sublist(0, 2);
        expect(await share(s), isFalse);

        expect(stories.updates, isEmpty);
        expect(await known(), isNot(contains('nour')));
      },
    );

    test('a change still waiting to be sent is not overwritten', () async {
      final s = await suggestion(StoryVisibility.private);
      final waiting = ProviderContainer(
        overrides: [
          remoteStoryRepositoryProvider.overrideWithValue(stories),
          remoteFamilyRepositoryProvider.overrideWithValue(family),
          waitingToSendProvider.overrideWith((ref) async => {'s-om-ali'}),
        ],
      );
      addTearDown(waiting.dispose);

      final done = await waiting.read(pendingInvitesProvider.notifier).share(s);

      expect(done, isFalse);
      expect(stories.updates, isEmpty);
    });

    test('not now: that pair is never asked again', () async {
      final s = await suggestion(StoryVisibility.private);

      await container.read(pendingInvitesProvider.notifier).dismiss(s);

      expect(await known(), contains('nour'));
      expect(stories.updates, isEmpty);
    });

    test('remember stores the members of that moment', () async {
      await PendingInviteStore().clear();
      final story = (await stories.getStory('s-om-ali').unwrap())!;

      await container.read(pendingInvitesProvider.notifier).remember(story);

      expect(await known(), {'demo-user', 'old', 'nour'});
    });
  });

  group('ShareSuggestionCard', () {
    Widget card({
      PersonGender? gender,
      bool busy = false,
      VoidCallback? onShare,
      VoidCallback? onDismiss,
    }) => Scaffold(
      body: SingleChildScrollView(
        child: ShareSuggestionCard(
          name: 'Nour',
          title: 'The first Om Ali',
          gender: gender,
          busy: busy,
          onShare: onShare ?? () {},
          onDismiss: onDismiss ?? () {},
        ),
      ),
    );

    testWidgets('words follow the gender; buttons call back', (t) async {
      var shared = 0;
      var later = 0;
      await t.pumpApp(
        card(
          gender: PersonGender.female,
          onShare: () => shared++,
          onDismiss: () => later++,
        ),
      );

      expect(
        find.text('Nour joined. Let her hear “The first Om Ali”?'),
        findsOneWidget,
      );
      await t.tap(find.text('Share'));
      await t.tap(find.text('Not now'));
      expect((shared, later), (1, 1));
      await t.expectAccessible();
    });

    testWidgets('unknown gender is neutral, Arabic RTL', (t) async {
      await t.pumpApp(card(), locale: const Locale('ar'));

      expect(
        find.text(l10nAr.shareSuggestion('other', 'Nour', 'The first Om Ali')),
        findsOneWidget,
      );
      await t.expectAccessible();
    });

    testWidgets('200 % text does not overflow', (t) async {
      await t.pumpApp(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: card(),
          ),
        ),
      );

      expect(t.takeException(), isNull);
    });

    testWidgets('a failed share shows a message and keeps the card', (t) async {
      final s = await suggestion(StoryVisibility.private);
      stories.fail = true;
      await t.pumpApp(
        UncontrolledProviderScope(
          container: container,
          child: Scaffold(body: ShareSuggestionSlot(suggestion: s)),
        ),
      );
      await t.pumpAndSettle();

      await t.tap(find.text('Share'));
      // Not pumpAndSettle: it would wait for the message to fade out.
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }

      expect(find.byType(ShareSuggestionCard), findsOneWidget);
      expect(find.text(l10nEn.shareSuggestionFailed), findsOneWidget);
      await t.pumpAndSettle();
    });
  });

  testWidgets('signed out: invites and recent searches are forgotten', (
    t,
  ) async {
    await RecentSearchesStore().add('sitto');

    await t.pumpWidget(
      ProviderScope(
        overrides: [currentUserIdProvider.overrideWithValue(null)],
        child: const ShareSearchPrivacy(child: SizedBox()),
      ),
    );
    await t.pumpAndSettle();

    expect(await PendingInviteStore().read(), isEmpty);
    expect(await RecentSearchesStore().read(), isEmpty);
  });
}
