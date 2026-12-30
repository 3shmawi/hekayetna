import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/domain/story_topics.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/story_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_app.dart';

final Story _story = Story(
  id: 's1',
  spaceId: 'sp',
  title: 'The first Om Ali',
  description: 'Sitto remembers the first pan.',
  topic: 'ramadan_eid_traditions',
  approxDateLabel: 'Ramadan, late 1950s',
  visibility: StoryVisibility.family,
  audioPath: 'a/b.wav',
  durationSeconds: 154,
  createdBy: 'me',
  createdAt: DateTime(2026),
);

String _clock(String position, String duration) =>
    StoryPlayer.clock(position, duration, const Locale('en'));

Widget _view({
  bool creator = true,
  PlayerState player = const PlayerState(),
  ValueChanged<StoryMenuAction>? onMenu,
  VoidCallback? onToggle,
  VoidCallback? onSpeed,
  Story? story,
  ValueChanged<Duration>? onSkip,
  bool? kept,
  VoidCallback? onKeep,
  Duration? resumeFrom,
  VoidCallback? onContinue,
  VoidCallback? onWords,
  VoidCallback? onReport,
  CardSending? sending,
  bool waiting = false,
  List<Person> people = const [],
}) => StoryView(
  story: story ?? _story,
  player: player,
  onSkip: onSkip ?? (_) {},
  kept: kept,
  onKeep: onKeep,
  resumeFrom: resumeFrom,
  onContinue: onContinue,
  onWords: onWords,
  onReport: onReport,
  sending: sending,
  waitingToSend: waiting,
  people: people,
  narratorName: 'Sitto',
  recordedBy: 'Recorded by Mona',
  isCreator: creator,
  visibilityNote: 'The whole family can hear this (8 people)',
  onToggle: onToggle ?? () {},
  onSeek: (_) {},
  onSpeed: onSpeed ?? () {},
  onMenu: onMenu ?? (_) {},
);

void main() {
  testWidgets('shows title, date, narrator, description and note', (t) async {
    await t.pumpApp(_view());
    expect(find.text('The first Om Ali'), findsOneWidget);
    expect(
      find.text(
        'Told by Sitto · Ramadan, late 1950s · '
        '${topicLabel(l10nEn, 'ramadan_eid_traditions')}',
      ),
      findsOneWidget,
    );
    expect(find.text('Recorded by Mona'), findsOneWidget);
    expect(find.text('Sitto remembers the first pan.'), findsOneWidget);
    expect(
      find.text('The whole family can hear this (8 people)'),
      findsOneWidget,
    );
    expect(find.text(_clock('0:00', '2:34')), findsOneWidget);
    expect(find.text('1×'), findsOneWidget);
    expect(find.text(l10nEn.visibilityWholeFamily), findsOneWidget);
    expect(find.byKey(const Key('story_words')), findsNothing);
  });

  testWidgets('the creator sees More with Edit, Who can listen, Delete', (
    t,
  ) async {
    final picked = <StoryMenuAction>[];
    await t.pumpApp(_view(onMenu: picked.add));
    await t.tap(find.byTooltip(l10nEn.storyMore));
    await t.pumpAndSettle();
    expect(find.text(l10nEn.storyEditDetails), findsOneWidget);
    expect(find.text(l10nEn.storyWhoCanListen), findsWidgets);
    await t.tap(find.text(l10nEn.storyDelete));
    expect(picked, [StoryMenuAction.delete]);
  });

  testWidgets('a listener sees no More menu and cannot change who listens', (
    t,
  ) async {
    final picked = <StoryMenuAction>[];
    await t.pumpApp(_view(creator: false, onMenu: picked.add));
    expect(find.byTooltip(l10nEn.storyMore), findsNothing);
    final row = find.byKey(const Key('story_who'));
    expect(
      find.descendant(of: row, matching: find.byType(AppPressable)),
      findsNothing,
    );
    await t.tap(row);
    expect(picked, isEmpty);
  });

  testWidgets('the creator changes who listens from the row', (t) async {
    final picked = <StoryMenuAction>[];
    await t.pumpApp(_view(onMenu: picked.add));
    await t.tap(find.byKey(const Key('story_who')));
    expect(picked, [StoryMenuAction.whoCanListen]);
  });

  testWidgets('a listener can only report; no edit or delete', (t) async {
    var reported = 0;
    await t.pumpApp(_view(creator: false, onReport: () => reported++));
    await t.tap(find.byTooltip(l10nEn.storyMore));
    await t.pumpAndSettle();
    expect(find.text(l10nEn.storyEditDetails), findsNothing);
    expect(find.text(l10nEn.storyDelete), findsNothing);
    await t.tap(find.byKey(const Key('story_report')));
    expect(reported, 1);
  });

  testWidgets('your own story has no report', (t) async {
    await t.pumpApp(_view(onReport: () {}));
    await t.tap(find.byTooltip(l10nEn.storyMore));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('story_report')), findsNothing);
  });

  testWidgets('chosen people: a count for the creator, none for others', (
    t,
  ) async {
    final chosen = _story.copyWith(
      visibility: StoryVisibility.selected,
      recipientUserIds: ['a', 'b', 'c'],
    );
    await t.pumpApp(_view(story: chosen));
    expect(find.text('3 people'), findsOneWidget);
    await t.pumpApp(_view(story: chosen, creator: false));
    expect(find.text('3 people'), findsNothing);
    expect(find.text(l10nEn.visibilitySelectedPeople), findsOneWidget);
    await t.pumpApp(
      _view(story: chosen.copyWith(recipientUserIds: ['a', 'b', 'c'])),
      locale: const Locale('ar'),
    );
    expect(find.text('٣ أشخاص'), findsOneWidget);
    await t.pumpApp(
      _view(story: _story.copyWith(visibility: StoryVisibility.private)),
    );
    expect(find.text(l10nEn.visibilityOnlyMe), findsOneWidget);
  });

  testWidgets('skip is off until the player has this story', (t) async {
    for (final player in const [
      PlayerState(),
      PlayerState(storyId: 'other', status: PlayerStatus.playing),
      PlayerState(storyId: 's1', status: PlayerStatus.loading),
      PlayerState(storyId: 's1', status: PlayerStatus.error),
    ]) {
      final skips = <Duration>[];
      await t.pumpApp(_view(player: player, onSkip: skips.add));
      await t.tap(find.byTooltip(l10nEn.storySkipBack));
      await t.tap(find.byTooltip(l10nEn.storySkipForward));
      expect(skips, isEmpty, reason: '${player.storyId} ${player.status}');
    }
  });

  testWidgets('skip calls back 15 seconds each way, left to right', (t) async {
    for (final locale in const [Locale('en'), Locale('ar')]) {
      final l10n = locale.languageCode == 'ar' ? l10nAr : l10nEn;
      final skips = <Duration>[];
      await t.pumpApp(
        _view(
          onSkip: skips.add,
          player: const PlayerState(storyId: 's1', status: PlayerStatus.paused),
        ),
        locale: locale,
      );
      await t.pumpAndSettle();
      await t.tap(find.byTooltip(l10n.storySkipBack));
      await t.tap(find.byTooltip(l10n.storySkipForward));
      expect(skips, const [Duration(seconds: -15), Duration(seconds: 15)]);
      final x = [
        for (final key in [
          'story_speed',
          'story_skip_back',
          'story_play',
          'story_skip_forward',
        ])
          t.getCenter(find.byKey(Key(key))).dx,
      ];
      expect(x, [...x]..sort(), reason: locale.languageCode);
    }
    expect(find.text('١٥'), findsNWidgets(2));
  });

  testWidgets('keep is hidden, off, on, or on and fixed', (t) async {
    final semantics = t.ensureSemantics();
    final button = find.byKey(const Key('story_keep'));
    await t.pumpApp(_view());
    expect(button, findsNothing);
    var tapped = 0;
    await t.pumpApp(_view(kept: false, onKeep: () => tapped++));
    await t.tap(button);
    expect(tapped, 1);
    expect(t.getSemantics(button), isSemantics(isToggled: false));
    await t.pumpApp(_view(kept: true, onKeep: () {}));
    expect(t.getSemantics(button), isSemantics(isToggled: true));
    await t.pumpApp(_view(kept: true));
    expect(
      t.getSemantics(button),
      isSemantics(isToggled: true, isEnabled: false),
    );
    semantics.dispose();
  });

  testWidgets('speed is named and says its value', (t) async {
    final semantics = t.ensureSemantics();
    await t.pumpApp(_view());
    expect(
      t.getSemantics(find.byKey(const Key('story_speed'))),
      isSemantics(label: l10nEn.storySpeedLabel, value: '1×', isButton: true),
    );
    semantics.dispose();
  });

  testWidgets('continue shows until the player has the story', (t) async {
    var continued = 0;
    await t.pumpApp(
      _view(
        resumeFrom: const Duration(seconds: 90),
        onContinue: () => continued++,
      ),
    );
    await t.tap(find.byKey(const Key('story_continue')));
    expect(continued, 1);
    await t.pumpApp(
      _view(
        resumeFrom: const Duration(seconds: 90),
        player: const PlayerState(storyId: 's1', status: PlayerStatus.paused),
      ),
    );
    expect(find.byKey(const Key('story_continue')), findsNothing);
  });

  testWidgets('words, player error, sending and waiting', (t) async {
    var words = 0;
    await t.pumpApp(
      _view(
        onWords: () => words++,
        sending: const CardSending(SendingPhase.preparing),
        waiting: true,
        player: const PlayerState(
          storyId: 's1',
          status: PlayerStatus.error,
          failure: NetworkFailure(),
        ),
      ),
    );
    await t.ensureVisible(find.byKey(const Key('story_words')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('story_words')));
    expect(words, 1);
    expect(find.text(const NetworkFailure().message(l10nEn)), findsOneWidget);
    expect(find.text(l10nEn.sendingPreparing), findsOneWidget);
    expect(
      find.text('Recorded by Mona · ${l10nEn.waitingToSend}'),
      findsOneWidget,
    );
  });

  testWidgets('accessible, playing and idle', (t) async {
    await t.pumpApp(
      withReducedMotion(
        _view(
          kept: false,
          onKeep: () {},
          onWords: () {},
          resumeFrom: const Duration(seconds: 90),
          onContinue: () {},
        ),
      ),
    );
    await t.expectAccessible();
    await t.pumpApp(
      withReducedMotion(
        _view(
          creator: false,
          onReport: () {},
          kept: true,
          onKeep: () {},
          player: const PlayerState(
            storyId: 's1',
            status: PlayerStatus.playing,
            position: Duration(seconds: 30),
            duration: Duration(seconds: 154),
          ),
        ),
      ),
    );
    await t.expectAccessible();
  });

  testWidgets('no overflow at 320 wide or with text at 200%', (t) async {
    const person = Person(
      id: 'p',
      spaceId: 'sp',
      fullName: 'Sitto Fatma Abdel Rahman El Sayed',
      createdBy: 'me',
    );
    Widget page(double scale) => Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: true,
        ),
        child: _view(
          story: _story.copyWith(
            title: 'The very long story about the night train to Aswan',
            visibility: StoryVisibility.selected,
            recipientUserIds: ['a', 'b'],
          ),
          kept: false,
          onKeep: () {},
          onWords: () {},
          people: [person],
          resumeFrom: const Duration(seconds: 90),
          onContinue: () {},
          player: const PlayerState(speed: 1.25),
        ),
      ),
    );
    for (final (size, scale) in const [
      (Size(320, 568), 1.0),
      (Size(320, 568), 2.0),
      (Size(375, 812), 2.0),
    ]) {
      for (final locale in const [Locale('en'), Locale('ar')]) {
        // From the top each time: the list keeps its scroll otherwise.
        await t.pumpWidget(const SizedBox());
        await t.pumpApp(page(scale), locale: locale);
        t.view
          ..physicalSize = size * 3
          ..devicePixelRatio = 3;
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: '$size $scale $locale');
        // With large text the player starts below the fold.
        await t.scrollUntilVisible(
          find.byKey(const Key('story_play')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        for (final key in [
          'story_speed',
          'story_skip_back',
          'story_play',
          'story_skip_forward',
          'story_keep',
        ]) {
          final box = t.getSize(find.byKey(Key(key)));
          expect(box.width, greaterThanOrEqualTo(48), reason: key);
          expect(box.height, greaterThanOrEqualTo(48), reason: key);
        }
        await t.drag(find.byType(ListView), const Offset(0, -2000));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: '$size $scale $locale');
      }
    }
  });

  testWidgets('play and speed call back; the player state drives the card', (
    t,
  ) async {
    var toggled = 0;
    var sped = 0;
    await t.pumpApp(
      _view(
        onToggle: () => toggled++,
        onSpeed: () => sped++,
        player: const PlayerState(
          storyId: 's1',
          status: PlayerStatus.playing,
          position: Duration(seconds: 72),
          duration: Duration(seconds: 154),
          speed: 1.5,
        ),
      ),
    );
    expect(find.text(_clock('1:12', '2:34')), findsOneWidget);
    expect(find.text('1.5×'), findsOneWidget);
    await t.tap(find.byTooltip(l10nEn.storyPause));
    await t.tap(find.text('1.5×'));
    expect(toggled, 1);
    expect(sped, 1);
  });

  testWidgets('another story playing does not move this card', (t) async {
    await t.pumpApp(
      _view(
        player: const PlayerState(
          storyId: 'other',
          status: PlayerStatus.playing,
          position: Duration(seconds: 90),
        ),
      ),
    );
    expect(find.byTooltip(l10nEn.storyPlay), findsOneWidget);
    expect(find.text(_clock('0:00', '2:34')), findsOneWidget);
  });

  testWidgets('not-shared and error states', (t) async {
    await t.pumpApp(const StoryStateView.notShared());
    expect(find.text(l10nEn.storyNotShared), findsOneWidget);
    var retried = 0;
    await t.pumpApp(
      StoryStateView.error(
        failure: const NetworkFailure(),
        onRetry: () => retried++,
      ),
    );
    await t.tap(find.text(l10nEn.retry));
    expect(retried, 1);
  });
}
