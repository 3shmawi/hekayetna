import 'dart:ui' show Tristate;

import 'package:family_stories/core/ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

const _longTitle =
    'How Giddu Ali walked from Shubra to Sayeda Zeinab in the rain to ask '
    'for Sitto’s hand, and what her father said at the door';
const _longTitleAr =
    'إزاي جدو علي مشي من شبرا للسيدة زينب في المطر عشان يطلب إيد ستو، '
    'وأبوها قال له إيه على الباب';

class _Probe {
  int played = 0;
  int opened = 0;
  int more = 0;
  int longPress = 0;
  final expanded = <bool>[];
}

Widget _card(
  _Probe p, {
  String title = 'The first Om Ali',
  String narrator = 'Sitto Fatma',
  List<CardPerson> people = const [('Giddu Ali', 'G'), ('Mama', 'M')],
  bool isNew = false,
  bool isPlaying = false,
  double width = 358,
}) => Scaffold(
  body: Center(
    child: SizedBox(
      width: width,
      child: HomeStoryCard(
        title: title,
        narratorName: narrator,
        subtitle: 'Today · Ramadan',
        durationSeconds: 724,
        position: isPlaying ? const Duration(seconds: 291) : null,
        progress: isPlaying ? 291 / 724 : null,
        heights: pseudoWaveform('s1'),
        people: people,
        isNew: isNew,
        isPlaying: isPlaying,
        onPlay: () => p.played++,
        onOpen: () => p.opened++,
        onMore: () => p.more++,
        onLongPress: () => p.longPress++,
        onExpandedChanged: p.expanded.add,
      ),
    ),
  ),
);

bool _isExpanded(WidgetTester tester, Finder f) {
  final button = find.ancestor(of: f, matching: find.byType(GestureDetector));
  final data = tester.getSemantics(button.first).getSemanticsData();
  return data.flagsCollection.isExpanded == Tristate.isTrue;
}

void main() {
  for (final locale in const [Locale('en'), Locale('ar')]) {
    final ar = locale.languageCode == 'ar';
    final long = ar ? _longTitleAr : _longTitle;

    testWidgets('${locale.languageCode}: an uncut title is plain text', (
      tester,
    ) async {
      final p = _Probe();
      await tester.pumpApp(_card(p), locale: locale);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('card_title')));
      await tester.pumpAndSettle();
      // Not a button: the tap falls through to the card (open).
      expect(p.opened, 1);
      expect(p.expanded, isEmpty);
      expect(find.byKey(const Key('card_chips')), findsNothing);
    });

    testWidgets('${locale.languageCode}: a cut title toggles the card', (
      tester,
    ) async {
      final p = _Probe();
      final handle = tester.ensureSemantics();
      await tester.pumpApp(_card(p, title: long), locale: locale);
      await tester.pumpAndSettle();
      expect(_isExpanded(tester, find.byKey(const Key('card_title'))), isFalse);
      await tester.tap(find.byKey(const Key('card_title')));
      await tester.pumpAndSettle();
      expect(p.opened, 0);
      expect(p.expanded, [true]);
      expect(find.byKey(const Key('card_chips')), findsOneWidget);
      expect(find.byKey(const Key('card_people')), findsNothing);
      expect(_isExpanded(tester, find.byKey(const Key('card_title'))), isTrue);
      await tester.tap(find.byKey(const Key('card_title')));
      await tester.pumpAndSettle();
      expect(p.expanded, [true, false]);
      expect(find.byKey(const Key('card_chips')), findsNothing);
      handle.dispose();
    });

    testWidgets('${locale.languageCode}: a cut people line opens the card', (
      tester,
    ) async {
      final p = _Probe();
      await tester.pumpApp(
        _card(
          p,
          narrator: ar ? 'طنط سميرة عبد الرحمن العشماوي' : 'Tante Samira',
          people: [
            (
              ar ? 'جدة زينب عبد الرحمن عبد الحميد' : 'Great-grandma Zeinab',
              'Z',
            ),
            ('Giddu', 'G'),
            ('Mama', 'M'),
            ('Uncle', 'U'),
            ('Nour', 'N'),
          ],
          width: 300,
        ),
        locale: locale,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('card_people')));
      await tester.pumpAndSettle();
      expect(p.expanded, [true]);
      expect(find.byKey(const Key('card_chips')), findsOneWidget);
    });
  }

  testWidgets('more, long press and play call their callbacks', (tester) async {
    final p = _Probe();
    await tester.pumpApp(_card(p, isNew: true));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('card_more')));
    await tester.tap(find.bySemanticsLabel(l10nEn.storyPlay));
    await tester.longPress(find.text('Sitto Fatma'));
    expect(p.more, 1);
    expect(p.played, 1);
    expect(p.longPress, 1);
    expect(find.text('New'), findsOneWidget);
  });

  testWidgets('the card exposes custom semantics actions', (tester) async {
    final p = _Probe();
    final handle = tester.ensureSemantics();
    await tester.pumpApp(_card(p));
    await tester.pumpAndSettle();
    final data = tester
        .getSemantics(find.byType(HomeStoryCard))
        .getSemanticsData();
    final labels = [
      for (final id in data.customSemanticsActionIds ?? <int>[])
        CustomSemanticsAction.getAction(id)!.label,
    ];
    expect(
      labels,
      containsAll([
        l10nEn.storyMenuPlay,
        l10nEn.storyMenuOpen,
        l10nEn.storyCardMore,
      ]),
    );
    handle.dispose();
  });

  testWidgets('playing shows pause and "4:51 / 12:04"', (tester) async {
    final p = _Probe();
    await tester.pumpApp(_card(p, isPlaying: true));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('4:51'), findsOneWidget);
    expect(find.bySemanticsLabel(l10nEn.storyPause), findsOneWidget);
  });

  testWidgets('the time uses Arabic-Indic digits in Arabic', (tester) async {
    final p = _Probe();
    await tester.pumpApp(_card(p), locale: const Locale('ar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('١٢:٠٤'), findsOneWidget);
  });

  testWidgets('hostile text renders without overflow', (tester) async {
    final p = _Probe();
    final huge = 'ا' * 10000;
    await tester.pumpApp(
      _card(
        p,
        title: '<script>alert(1)</script>$huge\u202E',
        narrator: 'N' * 10000,
        people: [(huge, 'H'), ('<b>x</b>', 'x'), ('\u202Eabc', 'a')],
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  // A 4 s story: whole seconds would leave the wave at 3 of 4.
  Future<double?> waveProgress(
    WidgetTester tester, {
    Duration? position,
    double? progress,
  }) async {
    await tester.pumpApp(
      withReducedMotion(
        Scaffold(
          body: VoiceStrip(
            durationSeconds: 4,
            heights: pseudoWaveform('s1'),
            position: position,
            progress: progress,
            isPlaying: position != null,
            onPlay: () {},
          ),
        ),
      ),
    );
    final paint = tester.widget<CustomPaint>(
      find.byWidgetPredicate((w) => w is CustomPaint && w.painter is WaveBars),
    );
    return (paint.painter! as WaveBars).progress;
  }

  testWidgets('the wave follows the real progress, not whole seconds', (
    tester,
  ) async {
    final wave = await waveProgress(
      tester,
      position: const Duration(milliseconds: 3900),
      progress: 0.975,
    );
    expect(wave, 0.975);
    expect(find.text('0:03 / 0:04'), findsOneWidget);
  });

  testWidgets('no position: an empty wave', (tester) async {
    expect(await waveProgress(tester, progress: 0.5), 0);
    expect(find.text('0:04'), findsOneWidget);
  });

  testWidgets('the time label never passes the total', (tester) async {
    await waveProgress(
      tester,
      position: const Duration(milliseconds: 5200),
      progress: 1,
    );
    expect(find.text('0:04 / 0:04'), findsOneWidget);
  });
}
