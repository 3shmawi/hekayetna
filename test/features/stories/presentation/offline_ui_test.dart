import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/core/media/audio_library.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/stories/data/last_visit_store.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_providers.dart';
import 'package:family_stories/features/stories/presentation/keep_person_switch.dart';
import 'package:family_stories/features/stories/presentation/story_feed_page.dart';
import 'package:family_stories/features/stories/presentation/story_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_library.dart';
import '../../../helpers/pump_app.dart';
import 'home/home_test_data.dart';

void main() {
  Future<Widget> home(FakeLibrary? library) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    return withReducedMotion(
      ProviderScope(
        overrides: [
          homeV2EnabledProvider.overrideWith((_) async => true),
          lastVisitStoreProvider.overrideWith((_) => LastVisitStore(prefs)),
          audioLibraryProvider.overrideWithValue(library),
        ],
        child: const StoryFeedPage(),
      ),
    );
  }

  // The demo story of the feed.
  const demo = 's-om-ali';

  for (final locale in ['en', 'ar']) {
    testWidgets('a card on the phone says so ($locale)', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpApp(
        await home(FakeLibrary(const AudioShelf(onPhone: {demo}))),
        locale: Locale(locale),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('on_phone_icon')), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          RegExp((locale == 'en' ? l10nEn : l10nAr).onThisPhone),
        ),
        findsWidgets,
      );
      await tester.expectAccessible();
      handle.dispose();
    });
  }

  testWidgets('the preview keeps a story', (tester) async {
    final library = FakeLibrary(const AudioShelf());
    await tester.pumpApp(await home(library));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('card_more')).first);
    await tester.pumpAndSettle();
    expect(find.text('Remove from this phone'), findsNothing);
    await tester.tap(find.text('Keep on this phone'));
    await tester.pumpAndSettle();

    expect(library.calls, ['pin story $demo']);
  });

  testWidgets('the preview removes a downloaded story', (tester) async {
    final library = FakeLibrary(
      const AudioShelf(onPhone: {demo}, kept: {demo}, pinnedStories: {demo}),
    );
    await tester.pumpApp(await home(library));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('card_more')).first);
    await tester.pumpAndSettle();
    expect(find.text('Keep on this phone'), findsNothing);
    await tester.tap(find.text('Remove from this phone'));
    await tester.pumpAndSettle();

    expect(library.calls, ['remove $demo']);
  });

  testWidgets('"On this phone" shows only what is here', (tester) async {
    await tester.pumpApp(await home(FakeLibrary(const AudioShelf())));
    await tester.pumpAndSettle();
    expect(find.text('The first Om Ali (sample)'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('rail_on_phone')));
    await tester.tap(find.byKey(const Key('rail_on_phone')));
    await tester.pumpAndSettle();

    expect(find.text('The first Om Ali (sample)'), findsNothing);
    expect(find.text('No stories are on this phone yet.'), findsOneWidget);
  });

  testWidgets('flag off: no icon, chip or menu items', (tester) async {
    await tester.pumpApp(await home(null));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('card_more')).first);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('rail_on_phone')), findsNothing);
    expect(find.byKey(const Key('on_phone_icon')), findsNothing);
    expect(find.text('Keep on this phone'), findsNothing);
  });

  testWidgets('the person switch keeps their stories', (tester) async {
    final library = FakeLibrary(const AudioShelf());
    await tester.pumpApp(
      ProviderScope(
        overrides: [audioLibraryProvider.overrideWithValue(library)],
        child: const Scaffold(body: KeepPersonSwitch(personId: 'sitto')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Keep their stories on this phone'));
    library.shelf.value = const AsyncValue.data(
      AudioShelf(pinnedPeople: {'sitto'}),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep their stories on this phone'));

    expect(library.calls, ['pin person sitto', 'unpin person sitto']);
    await tester.expectAccessible();
  });

  testWidgets('the story page offers "Continue from 4:51"', (tester) async {
    var continued = 0;
    Widget view({PlayerState player = const PlayerState()}) =>
        withReducedMotion(
          StoryView(
            story: homeStories().first,
            player: player,
            narratorName: 'Sitto',
            isCreator: false,
            visibilityNote: 'note',
            onToggle: () {},
            onSeek: (_) {},
            onSpeed: () {},
            onMenu: (_) {},
            resumeFrom: const Duration(seconds: 291),
            onContinue: () => continued++,
          ),
        );

    await tester.pumpApp(view());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue from 4:51'));
    await tester.expectAccessible();
    await tester.pumpApp(
      view(
        player: const PlayerState(storyId: 'n1', status: PlayerStatus.playing),
      ),
    );
    await tester.pump();

    expect(continued, 1);
    expect(find.byKey(const Key('story_continue')), findsNothing);
  });

  testWidgets('a card draws the icon only when told', (tester) async {
    Widget card({required bool onPhone}) => Scaffold(
      body: HomeStoryCard(
        title: 'Om Ali',
        narratorName: 'Sitto',
        subtitle: 'Today',
        durationSeconds: 60,
        heights: const [0.5],
        people: const [],
        onPlay: () {},
        onOpen: () {},
        onMore: () {},
        onLongPress: () {},
        onPhone: onPhone,
      ),
    );

    await tester.pumpApp(card(onPhone: false));
    expect(find.byKey(const Key('on_phone_icon')), findsNothing);
    await tester.pumpApp(card(onPhone: true));
    expect(find.byKey(const Key('on_phone_icon')), findsOneWidget);
  });
}
