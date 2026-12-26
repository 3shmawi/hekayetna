import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/features/transcripts/data/demo_transcript_repository.dart';
import 'package:family_stories/features/transcripts/data/models.dart';
import 'package:family_stories/features/transcripts/presentation/transcript_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_app.dart';

List<TranscriptSegment> _many(int count) => [
  for (var i = 0; i < count; i++)
    TranscriptSegment(
      startMs: i * 1000,
      endMs: (i + 1) * 1000,
      text: 'line $i',
    ),
];

StoryWords _ready(List<TranscriptSegment> lines) =>
    StoryWords(status: TranscriptStatus.ready, segments: lines);

/// The view with a player position the test moves, as a clock would.
class _Clocked extends StatelessWidget {
  const _Clocked(this.position, this.lines, {this.onLine});

  final ValueNotifier<Duration?> position;
  final List<TranscriptSegment> lines;
  final ValueChanged<TranscriptSegment>? onLine;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: position,
    builder: (context, at, _) => TranscriptView(
      words: _ready(lines),
      position: at,
      onLine: onLine ?? (_) {},
    ),
  );
}

void main() {
  const sample = DemoTranscriptRepository.sampleSegments;

  Finder line(String text) => find.text(text);

  bool selected(WidgetTester t, String text) => t
      .widgetList<Semantics>(
        find.ancestor(of: line(text), matching: find.byType(Semantics)),
      )
      .any((s) => s.properties.selected ?? false);

  testWidgets('highlights the line being said and seeks on a tap', (t) async {
    final position = ValueNotifier<Duration?>(null);
    final tapped = <int>[];
    await t.pumpApp(
      _Clocked(position, sample, onLine: (s) => tapped.add(s.startMs)),
    );
    await t.pumpAndSettle();
    expect(find.text(l10nEn.transcriptNote), findsOneWidget);

    position.value = const Duration(seconds: 10);
    await t.pumpAndSettle();
    expect(selected(t, sample[1].text), isTrue);
    expect(selected(t, sample[0].text), isFalse);
    position.value = const Duration(seconds: 22);
    await t.pumpAndSettle();
    expect(selected(t, sample[2].text), isTrue);

    await t.tap(line(sample[3].text));
    expect(tapped, [34000]);
    await t.expectAccessible();
  });

  testWidgets('each line reads in its own direction', (t) async {
    await t.pumpApp(TranscriptView(words: _ready(sample), onLine: (_) {}));

    expect(
      t.widget<Text>(line(sample[0].text)).textDirection,
      TextDirection.ltr,
    );
    expect(
      t.widget<Text>(line(sample[3].text)).textDirection,
      TextDirection.rtl,
    );
  });

  testWidgets('keeps the current line in view until the person scrolls', (
    t,
  ) async {
    final position = ValueNotifier<Duration?>(Duration.zero);
    await t.pumpApp(_Clocked(position, _many(200)));
    await t.pumpAndSettle();

    position.value = const Duration(seconds: 120);
    await t.pumpAndSettle();
    expect(line('line 120').hitTestable(), findsOneWidget);
    expect(find.byKey(const Key('transcript_back_to_line')), findsNothing);

    await t.drag(find.byType(ListView), const Offset(0, 600));
    await t.pumpAndSettle();
    final reading = t.getTopLeft(find.byType(ListView));
    position.value = const Duration(seconds: 150);
    await t.pumpAndSettle();
    expect(line('line 150'), findsNothing, reason: 'the list stayed put');
    expect(t.getTopLeft(find.byType(ListView)), reading);

    await t.tap(find.byKey(const Key('transcript_back_to_line')));
    await t.pumpAndSettle();
    expect(line('line 150').hitTestable(), findsOneWidget);
    expect(find.byKey(const Key('transcript_back_to_line')), findsNothing);
  });

  testWidgets('search shows the matching lines and survives odd input', (
    t,
  ) async {
    final counts = <int>[];
    await t.pumpApp(
      TranscriptView(
        words: _ready(sample),
        onLine: (_) {},
        onSearched: counts.add,
      ),
    );
    Future<void> type(String text) async {
      await t.enterText(find.byKey(const Key('transcript_search')), text);
      await t.pumpAndSettle();
    }

    await type('SHUBRA');
    expect(line(sample[0].text), findsOneWidget);
    expect(line(sample[1].text), findsNothing);
    await type('اللبن');
    expect(line(sample[3].text), findsOneWidget);
    for (final odd in [
      '.*',
      '(((',
      "'; drop table stories;--",
      'a' * 5000,
      '\u202E\u200F',
    ]) {
      await type(odd);
      expect(t.takeException(), isNull, reason: odd);
    }
    await type('zzz');
    expect(find.text(l10nEn.transcriptNoMatch), findsOneWidget);
    await type('   ');
    expect(line(sample[1].text), findsOneWidget);
    expect(counts.first, 1);
  });

  testWidgets('every other state says what is going on', (t) async {
    var reloads = 0;
    var again = 0;
    Future<void> show(
      StoryWords? words, {
      bool loading = false,
      AppFailure? failure,
      bool creator = false,
    }) async {
      await t.pumpApp(
        withReducedMotion(
          TranscriptView(
            words: words,
            loading: loading,
            failure: failure,
            onReload: () => reloads++,
            onTryAgain: creator ? () => again++ : null,
            onLine: (_) {},
          ),
        ),
      );
      await t.pump();
    }

    await show(null, loading: true);
    expect(find.bySemanticsLabel(l10nEn.loading), findsOneWidget);

    for (final status in [
      TranscriptStatus.queued,
      TranscriptStatus.processing,
    ]) {
      await show(StoryWords(status: status));
      expect(find.text(l10nEn.transcriptWaiting), findsOneWidget);
    }
    await t.tap(find.text(l10nEn.transcriptCheckAgain));
    expect(reloads, 1);
    await t.expectAccessible();

    await show(const StoryWords(status: TranscriptStatus.failed));
    expect(find.text(l10nEn.transcriptFailed), findsOneWidget);
    expect(find.text(l10nEn.retry), findsNothing);
    await show(
      const StoryWords(status: TranscriptStatus.failed),
      creator: true,
    );
    await t.tap(find.text(l10nEn.retry));
    expect(again, 1);
    await t.expectAccessible();

    await show(const StoryWords(status: TranscriptStatus.ready));
    expect(find.text(l10nEn.transcriptEmpty), findsOneWidget);
    await show(const StoryWords());
    expect(find.text(l10nEn.transcriptNone), findsOneWidget);
    await show(null, failure: const NetworkFailure());
    expect(find.text(l10nEn.errorNetwork), findsOneWidget);
    await t.tap(find.text(l10nEn.retry));
    expect(reloads, 2);
    await show(null);
    expect(find.text(l10nEn.storyNotShared), findsOneWidget);
  });

  testWidgets('fits 200 % text in Arabic on the lines and the states', (
    t,
  ) async {
    Widget big(Widget child) => Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: const TextScaler.linear(2),
          disableAnimations: true,
        ),
        child: child,
      ),
    );
    final long = [
      const TranscriptSegment(startMs: 0, endMs: 1, text: 'كلمة '),
      TranscriptSegment(startMs: 1000, endMs: 2000, text: 'w' * 1000),
    ];
    await t.pumpApp(
      big(TranscriptView(words: _ready(long), onLine: (_) {})),
      locale: const Locale('ar'),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);

    await t.pumpApp(
      big(
        TranscriptView(
          words: const StoryWords(status: TranscriptStatus.failed),
          onTryAgain: () {},
          onLine: (_) {},
        ),
      ),
      locale: const Locale('ar'),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
