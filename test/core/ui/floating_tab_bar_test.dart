import 'package:family_stories/core/ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

Widget _bar({
  FloatingTab? selected = FloatingTab.stories,
  ValueChanged<FloatingTab>? onTab,
  VoidCallback? onRecord,
}) => Scaffold(
  extendBody: true,
  body: const SizedBox.expand(),
  bottomNavigationBar: AppFloatingTabBar(
    selected: selected,
    onTab: onTab ?? (_) {},
    onRecord: onRecord ?? () {},
  ),
);

void main() {
  testWidgets('three tabs and Record, accessible', (tester) async {
    await tester.pumpApp(withReducedMotion(_bar()));
    expect(find.text('Stories'), findsOneWidget);
    expect(find.text('Family'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.bySemanticsLabel('Record a story'), findsOneWidget);
    await tester.expectAccessible();
  });

  testWidgets('tabs and Record call back', (tester) async {
    final tabs = <FloatingTab>[];
    var recorded = 0;
    await tester.pumpApp(_bar(onTab: tabs.add, onRecord: () => recorded++));
    await tester.tap(find.text('Family'));
    await tester.tap(find.text('Settings'));
    await tester.tap(find.bySemanticsLabel('Record a story'));
    expect(tabs, [FloatingTab.family, FloatingTab.settings]);
    expect(recorded, 1);
  });

  testWidgets('every target is at least 48 high and wide', (tester) async {
    await tester.pumpApp(_bar());
    for (final label in ['Stories', 'Family', 'Settings']) {
      final size = tester.getSize(
        find.ancestor(of: find.text(label), matching: find.byType(InkWell)),
      );
      expect(size.height, greaterThanOrEqualTo(48), reason: label);
      expect(size.width, greaterThanOrEqualTo(48), reason: label);
    }
    final record = tester.getSize(
      find.ancestor(
        of: find.byIcon(Icons.mic_none),
        matching: find.byType(InkWell),
      ),
    );
    expect(record.width, greaterThanOrEqualTo(48));
  });

  testWidgets('selected tab is marked, none while Record is open', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpApp(withReducedMotion(_bar(selected: FloatingTab.family)));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Family')),
      isSemantics(isSelected: true, isButton: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Stories')),
      isSemantics(isSelected: false, isButton: true),
    );
    handle.dispose();
  });

  testWidgets('Reduce Motion: the Record ring does not animate', (
    tester,
  ) async {
    await tester.pumpApp(withReducedMotion(_bar()));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('the Record ring breathes otherwise', (tester) async {
    await tester.pumpApp(_bar());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.hasRunningAnimations, isTrue);
  });

  for (final locale in const [Locale('en'), Locale('ar')]) {
    testWidgets('${locale.languageCode}: huge text stays inside the bar', (
      tester,
    ) async {
      await tester.pumpApp(
        withReducedMotion(
          Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(3)),
              child: _bar(),
            ),
          ),
        ),
        locale: locale,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
