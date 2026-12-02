import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/core/ui/visibility_picker.dart';
import 'package:family_stories/core/ui/wave_bars.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

extension on WidgetTester {
  Future<void> pumpWidgetOnScaffold(Widget widget) =>
      pumpApp(Scaffold(body: widget));
}

void main() {
  group('pseudoWaveform', () {
    test('is the same for the same story and differs between stories', () {
      expect(pseudoWaveform('story-1'), pseudoWaveform('story-1'));
      expect(pseudoWaveform('story-1'), isNot(pseudoWaveform('story-2')));
    });

    test('has the asked number of bars, each 0.3 to 0.95 high', () {
      final bars = pseudoWaveform('x', count: 40);
      expect(bars, hasLength(40));
      expect(bars.every((v) => v >= 0.3 && v <= 0.95), isTrue);
    });

    test('an empty seed still gives bars', () {
      expect(pseudoWaveform(''), hasLength(28));
    });
  });

  group('AudioPlayerCard without a waveform', () {
    testWidgets('draws bars from the seed and still seeks on tap', (
      tester,
    ) async {
      final seeks = <double>[];
      await tester.pumpWidgetOnScaffold(
        AudioPlayerCard(
          subtitle: 'Told by Sitto',
          eyebrow: 'Told by',
          name: 'Sitto Fatma',
          position: '1:12',
          duration: '2:34',
          isPlaying: false,
          speed: '1×',
          waveform: const [],
          seed: 'story-1',
          onToggle: () {},
          onSeek: seeks.add,
          onSpeed: () {},
        ),
      );
      final bar = find.byKey(const Key('waveform-scrubber'));
      final rect = tester.getRect(bar);
      expect(rect.height, greaterThan(0));
      await tester.tapAt(Offset(rect.left + rect.width * 0.5, rect.center.dy));
      expect(seeks.single, closeTo(0.5, 0.05));
    });
  });

  group('VisibilityPicker', () {
    testWidgets('each option shows its explanation; the consequence is a box', (
      tester,
    ) async {
      await tester.pumpWidgetOnScaffold(
        VisibilityPicker(
          value: StoryVisibility.selectedPeople,
          onChanged: (_) {},
          consequenceText: '3 people can hear this: Mama, Omar, Nour.',
          selectedPeople: const Text('PEOPLE'),
        ),
      );
      expect(find.text('Private until you share it.'), findsOneWidget);
      expect(find.text('PEOPLE'), findsOneWidget);
      expect(find.byType(VisibilityOptionCard), findsNWidgets(3));
      expect(
        find.descendant(
          of: find.byType(ConsequenceBox),
          matching: find.text('3 people can hear this: Mama, Omar, Nour.'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('the people chips only show while Selected people is chosen', (
      tester,
    ) async {
      await tester.pumpWidgetOnScaffold(
        VisibilityPicker(
          value: StoryVisibility.onlyMe,
          onChanged: (_) {},
          consequenceText: 'Only you can hear this.',
          selectedPeople: const Text('PEOPLE'),
        ),
      );
      expect(find.text('PEOPLE'), findsNothing);
    });
  });

  testWidgets('AppTag shows its label and ellipsizes a long one', (
    tester,
  ) async {
    await tester.pumpWidgetOnScaffold(
      const SizedBox(width: 120, child: AppTag('A very long narrator name')),
    );
    expect(find.text('A very long narrator name'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
