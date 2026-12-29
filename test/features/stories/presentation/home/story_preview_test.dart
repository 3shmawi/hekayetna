import 'package:family_stories/features/stories/presentation/home/widgets/story_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/pump_app.dart';

/// A button that opens the preview and keeps what it returned.
class _Host extends StatefulWidget {
  const _Host({required this.isCreator, required this.onResult});

  final bool isCreator;
  final ValueChanged<StoryMenuActionV2?> onResult;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: TextButton(
        onPressed: () async {
          final action = await showStoryPreview(
            context,
            StoryPreviewData(
              narratorName: 'Sitto Fatma',
              details: 'Today · Ramadan · 12:04',
              title: 'The first Om Ali',
              people: const [('Giddu Ali', 'G'), ('Mama', 'M')],
              isCreator: widget.isCreator,
            ),
          );
          widget.onResult(action);
        },
        child: const Text('open'),
      ),
    ),
  );
}

void main() {
  Future<void> open(
    WidgetTester tester, {
    required bool creator,
    required List<StoryMenuActionV2?> results,
    bool reduced = false,
  }) async {
    final host = _Host(isCreator: creator, onResult: results.add);
    await tester.pumpApp(reduced ? withReducedMotion(host) : host);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('the creator gets four actions and the full details', (
    tester,
  ) async {
    final results = <StoryMenuActionV2?>[];
    await open(tester, creator: true, results: results);
    expect(find.text('Play'), findsOneWidget);
    expect(find.text('Open story'), findsOneWidget);
    expect(find.text('Who can listen'), findsOneWidget);
    expect(find.text('Share with family'), findsOneWidget);
    expect(find.text('The first Om Ali'), findsOneWidget);
    expect(find.text('Today · Ramadan · 12:04'), findsOneWidget);
    expect(find.text('In this story:'), findsOneWidget);
    expect(find.text('Giddu Ali'), findsOneWidget);
    await tester.tap(find.text('Share with family'));
    await tester.pumpAndSettle();
    expect(results, [StoryMenuActionV2.shareFamily]);
  });

  testWidgets('others get Play and Open only', (tester) async {
    final results = <StoryMenuActionV2?>[];
    await open(tester, creator: false, results: results);
    expect(find.text('Play'), findsOneWidget);
    expect(find.text('Open story'), findsOneWidget);
    expect(find.text('Who can listen'), findsNothing);
    expect(find.text('Share with family'), findsNothing);
    await tester.tap(find.text('Play'));
    await tester.pumpAndSettle();
    expect(results, [StoryMenuActionV2.play]);
  });

  testWidgets('tapping outside closes it and returns null', (tester) async {
    final results = <StoryMenuActionV2?>[];
    await open(tester, creator: true, results: results);
    await tester.tapAt(const Offset(5, 780));
    await tester.pumpAndSettle();
    expect(results, [null]);
    expect(find.text('Open story'), findsNothing);
  });

  testWidgets('Reduce Motion: it still opens and closes', (tester) async {
    final results = <StoryMenuActionV2?>[];
    await open(tester, creator: true, results: results, reduced: true);
    expect(find.text('Open story'), findsOneWidget);
    await tester.tapAt(const Offset(5, 780));
    await tester.pumpAndSettle();
    expect(results, [null]);
  });

  testWidgets('menu rows are 48 high buttons', (tester) async {
    final results = <StoryMenuActionV2?>[];
    final handle = tester.ensureSemantics();
    await open(tester, creator: true, results: results);
    final size = tester.getSize(
      find.ancestor(of: find.text('Play'), matching: find.byType(InkWell)),
    );
    expect(size.height, greaterThanOrEqualTo(48));
    handle.dispose();
  });

  testWidgets('no text carries the debug underline', (tester) async {
    await open(tester, creator: true, results: []);
    for (final label in [
      'Sitto Fatma',
      'Today · Ramadan · 12:04',
      'The first Om Ali',
      'In this story:',
      'Play',
    ]) {
      final text = tester.widget<RichText>(
        find.descendant(of: find.text(label), matching: find.byType(RichText)),
      );
      expect(
        text.text.style?.decoration ?? TextDecoration.none,
        TextDecoration.none,
        reason: label,
      );
    }
  });
}
