import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/ui/wave_bars.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/pump_app.dart';
import 'home_test_data.dart';

void main() {
  testWidgets('an anniversary card sits above everything in the list', (
    tester,
  ) async {
    await tester.pumpApp(homeView(anniversarySlot: const Text('CARD')));
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.text('CARD')).dy,
      lessThan(
        tester.getTopLeft(find.text('Search stories, people, topics')).dy,
      ),
    );
  });

  testWidgets('new and earlier sections with the count', (tester) async {
    await tester.pumpApp(homeView());
    await tester.pumpAndSettle();
    expect(find.text('Hekayetna'), findsOneWidget);
    expect(find.text('The Ashmawy family'), findsOneWidget);
    expect(find.text('Search stories, people, topics'), findsOneWidget);
    expect(find.text('New since your last visit'), findsOneWidget);
    expect(find.text('3 new'), findsOneWidget);
    expect(find.text('The first Om Ali'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('Earlier'), findsOneWidget);
    expect(find.text('Stories'), findsNothing);
    // Today / yesterday / a date in the subtitles.
    expect(find.textContaining('Today · Ramadan'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
  });

  testWidgets('Arabic: localized count and digits', (tester) async {
    await tester.pumpApp(homeView(), locale: const Locale('ar'));
    await tester.pumpAndSettle();
    expect(find.text('٣ جديدة'), findsOneWidget);
    expect(find.text('جديد من آخر زيارة'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('قبل كده'), findsOneWidget);
  });

  testWidgets('nothing new: only "Stories"', (tester) async {
    await tester.pumpApp(homeView(lastVisit: DateTime(2026, 12, 6, 11)));
    await tester.pumpAndSettle();
    expect(find.text('Stories'), findsOneWidget);
    expect(find.text('New since your last visit'), findsNothing);
    expect(find.text('Earlier'), findsNothing);
    expect(find.textContaining(' new'), findsNothing);
  });

  testWidgets('a first visit has nothing new', (tester) async {
    await tester.pumpApp(homeView(firstVisit: true));
    await tester.pumpAndSettle();
    expect(find.text('Stories'), findsOneWidget);
    expect(find.text('New since your last visit'), findsNothing);
  });

  testWidgets('the rail filters: callbacks and rings', (tester) async {
    final picked = <String?>[];
    final handle = tester.ensureSemantics();
    await tester.pumpApp(homeView(onPerson: picked.add));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('rail_all')), findsOneWidget);
    // Everyone who narrated, newest story first.
    expect(find.byKey(const Key('rail_fatma')), findsOneWidget);
    expect(find.byKey(const Key('rail_nour')), findsNothing);
    expect(find.bySemanticsLabel('Sitto Fatma, has new stories'), findsOne);
    expect(find.bySemanticsLabel('Uncle Hassan'), findsOneWidget);
    await tester.tap(find.byKey(const Key('rail_ali')));
    await tester.tap(find.byKey(const Key('rail_all')));
    expect(picked, ['ali', null]);
    handle.dispose();
  });

  testWidgets('a selected person narrows the lists, not the rail', (
    tester,
  ) async {
    await tester.pumpApp(homeView(selected: 'ali'));
    await tester.pumpAndSettle();
    expect(find.text('How Giddu met Sitto'), findsOneWidget);
    expect(find.text('The first Om Ali'), findsNothing);
    expect(find.byKey(const Key('rail_hassan')), findsOneWidget);
    expect(find.text('1 new'), findsOneWidget);
  });

  testWidgets('loading: skeletons, header stays', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpApp(
      withReducedMotion(homeView(stories: const AsyncLoading())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hekayetna'), findsOneWidget);
    expect(find.bySemanticsLabel('Loading…'), findsOneWidget);
    expect(find.text('Earlier'), findsNothing);
    handle.dispose();
  });

  testWidgets('error: message and Retry', (tester) async {
    var retried = 0;
    await tester.pumpApp(
      homeView(
        stories: const AsyncError<List<Story>>(
          NetworkFailure(),
          StackTrace.empty,
        ),
        onRetry: () => retried++,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hekayetna'), findsOneWidget);
    expect(find.byKey(const Key('home_search_field')), findsOneWidget);
    await tester.tap(find.text(l10nEn.retry));
    expect(retried, 1);
  });

  testWidgets('a new family: steps and the questions link', (tester) async {
    var seen = 0;
    await tester.pumpApp(
      withReducedMotion(
        homeView(
          stories: const AsyncData([]),
          solo: true,
          onSeeQuestions: () => seen++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No stories yet'), findsOneWidget);
    expect(find.textContaining('Record someone in your family'), findsOne);
    expect(find.byKey(const Key('home_search_field')), findsNothing);
    await tester.tap(find.byKey(const Key('home_empty_link')));
    expect(seen, 1);
    await tester.expectAccessible();
  });

  testWidgets('the search pill opens search', (tester) async {
    var opened = 0;
    await tester.pumpApp(homeView(onSearch: () => opened++));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home_search_field')));
    expect(opened, 1);
  });

  testWidgets('Home is accessible (content, solo family)', (tester) async {
    await tester.pumpApp(withReducedMotion(homeView(solo: true)));
    await tester.expectAccessible();
  });

  testWidgets('long titles and nine people stay accessible', (tester) async {
    await tester.pumpApp(
      withReducedMotion(
        homeView(
          stories: AsyncData([
            homeStory(
              'long',
              at: DateTime(2026, 12, 6, 9),
              title:
                  'How Giddu Ali walked from Shubra to Sayeda Zeinab in the '
                  'rain to ask for Sitto’s hand, and what her father said',
              narrators: ['fatma', 'ali', 'mama', 'hassan'],
              people: ['fatma', 'ali', 'mama', 'hassan', 'nour'],
            ),
          ]),
        ),
      ),
    );
    await tester.expectAccessible();
    await tester.tap(find.byKey(const Key('card_title')));
    await tester.expectAccessible();
  });

  testWidgets('Home is accessible in Arabic', (tester) async {
    await tester.pumpApp(
      withReducedMotion(homeView()),
      locale: const Locale('ar'),
    );
    await tester.expectAccessible();
  });

  testWidgets('Reduce Motion: no loops, no entrances', (tester) async {
    await tester.pumpApp(
      withReducedMotion(
        homeView(
          solo: true,
          player: const PlayerState(
            storyId: 'n1',
            status: PlayerStatus.playing,
            position: Duration(seconds: 60),
            duration: Duration(seconds: 724),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('with motion, the invite button pulses', (tester) async {
    await tester.pumpApp(homeView(solo: true));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.hasRunningAnimations, isTrue);
    // And a family with others does not pulse once the cards settled.
    await tester.pumpApp(homeView());
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 3));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('the playing story shows progress and reports visibility', (
    tester,
  ) async {
    final seen = <bool>[];
    await tester.pumpApp(
      withReducedMotion(
        homeView(
          onPlayingCardVisible: seen.add,
          player: const PlayerState(
            storyId: 'n1',
            status: PlayerStatus.playing,
            position: Duration(seconds: 291),
            duration: Duration(seconds: 724),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('4:51'), findsOneWidget);
    expect(seen, [true]);
  });

  testWidgets('long press opens the preview; Play comes back', (tester) async {
    final actions = <Object>[];
    final via = <String>[];
    await tester.pumpApp(
      withReducedMotion(
        homeView(
          onMenuAction: (_, a) => actions.add(a),
          onPreviewOpened: via.add,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.longPress(find.text('The first Om Ali'));
    await tester.pumpAndSettle();
    expect(via, ['long_press']);
    expect(find.text('Open story'), findsOneWidget);
    await tester.tap(find.text('Open story'));
    await tester.pumpAndSettle();
    expect(actions.single.toString(), contains('open'));
    await tester.tap(find.byKey(const Key('card_more')).first);
    await tester.pumpAndSettle();
    expect(via, ['long_press', 'more_button']);
  });

  testWidgets('hostile names and titles render without errors', (tester) async {
    final long = 'x' * 10000;
    await tester.pumpApp(
      withReducedMotion(
        homeView(
          names: {
            ...homeNames,
            'fatma': '<script>alert(1)</script>$long',
            'ali': '\u202Eإبراهيم',
          },
          stories: AsyncData([
            homeStory(
              'h1',
              at: DateTime(2026, 12, 6, 9),
              title: '$long <b>bold</b> \u202E',
              people: ['fatma', 'ali', 'mama', 'hassan', 'nour'],
              narrators: ['fatma', 'ali'],
            ),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a 320 wide phone at 200 % text does not overflow', (
    tester,
  ) async {
    await tester.pumpApp(
      withReducedMotion(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: homeView(),
          ),
        ),
      ),
    );
    tester.view
      ..physicalSize = const Size(320, 640) * 3
      ..devicePixelRatio = 3;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a finished story fills the wave, however long it really was', (
    tester,
  ) async {
    await tester.pumpApp(
      withReducedMotion(
        homeView(
          stories: AsyncData([
            homeStory('s', at: DateTime(2026, 12, 6, 9), seconds: 4),
          ]),
          player: const PlayerState(
            storyId: 's',
            status: PlayerStatus.completed,
            position: Duration(milliseconds: 3600),
            duration: Duration(milliseconds: 3600),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final paint = tester.widget<CustomPaint>(
      find.byWidgetPredicate((w) => w is CustomPaint && w.painter is WaveBars),
    );
    expect((paint.painter! as WaveBars).progress, 1);
  });
}
