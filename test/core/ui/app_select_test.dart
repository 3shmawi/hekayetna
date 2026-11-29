import 'package:family_stories/core/ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

Widget _select({
  int? value = 1,
  ValueChanged<int>? onChanged,
  List<AppOption<int>>? options,
}) => AppScaffold(
  title: 't',
  body: Padding(
    padding: const EdgeInsets.all(16),
    child: AppSelectField<int>(
      fieldKey: const Key('f'),
      label: 'Relation',
      value: value,
      options:
          options ??
          const [
            AppOption(value: 0, label: 'Parent'),
            AppOption(value: 1, label: 'Sibling'),
          ],
      onChanged: onChanged,
    ),
  ),
);

void main() {
  group('AppSelectField', () {
    testWidgets('shows the selected label, picks a value and calls back', (
      t,
    ) async {
      int? picked;
      await t.pumpApp(_select(onChanged: (v) => picked = v));
      expect(find.text('Sibling'), findsOneWidget);
      await t.expectAccessible();
      await t.tap(find.text('Sibling'));
      await t.pumpAndSettle();
      expect(find.text('Parent'), findsOneWidget);
      await t.tap(find.text('Parent'));
      await t.pumpAndSettle();
      expect(picked, 0);
      expect(find.text('Parent'), findsNothing);
    });

    testWidgets('is disabled when onChanged is null', (t) async {
      await t.pumpApp(_select());
      await t.tap(find.text('Sibling'));
      await t.pumpAndSettle();
      expect(find.text('Parent'), findsNothing);
    });

    testWidgets('semantics label has the selected label', (t) async {
      final h = t.ensureSemantics();
      await t.pumpApp(_select(onChanged: (_) {}));
      expect(find.bySemanticsLabel('Relation: Sibling'), findsOneWidget);
      h.dispose();
    });

    testWidgets('searches long lists, Arabic included', (t) async {
      int? picked;
      final options = [
        for (var i = 0; i < 10; i++) AppOption(value: i, label: 'Person $i'),
        const AppOption(value: 99, label: 'محمد'),
      ];
      await t.pumpApp(
        _select(value: null, options: options, onChanged: (v) => picked = v),
      );
      await t.tap(find.byKey(const Key('f')));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'محم');
      await t.pumpAndSettle();
      expect(find.text('Person 3'), findsNothing);
      expect(find.text('محمد'), findsOneWidget);
      await t.expectAccessible();
      await t.tap(find.text('محمد'));
      await t.pumpAndSettle();
      expect(picked, 99);
    });

    testWidgets('a 500-character label does not overflow', (t) async {
      final long = 'x' * 500;
      await t.pumpApp(
        _select(
          options: [AppOption(value: 1, label: long)],
          onChanged: (_) {},
        ),
      );
      expect(t.takeException(), isNull);
      await t.tap(find.byKey(const Key('f')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  });

  group('AppChoiceList', () {
    testWidgets('tapping changes the selection; semantics report checked', (
      t,
    ) async {
      final h = t.ensureSemantics();
      var value = 0;
      await t.pumpApp(
        StatefulBuilder(
          builder: (context, setState) => AppScaffold(
            title: 't',
            body: AppChoiceList<int>(
              label: 'Who',
              value: value,
              onChanged: (v) => setState(() => value = v),
              options: const [
                AppOption(value: 0, label: 'Only me', subtitle: 'Private'),
                AppOption(value: 1, label: 'Family'),
              ],
            ),
          ),
        ),
      );
      expect(
        t.getSemantics(find.text('Only me')),
        isSemantics(isChecked: true),
      );
      await t.tap(find.text('Family'));
      await t.pumpAndSettle();
      expect(value, 1);
      expect(t.getSemantics(find.text('Family')), isSemantics(isChecked: true));
      await t.expectAccessible();
      h.dispose();
    });
  });

  group('AppMenuButton', () {
    testWidgets('opens, destructive uses error colour, selects after close', (
      t,
    ) async {
      String? picked;
      await t.pumpApp(
        AppScaffold(
          title: 't',
          actions: [
            AppMenuButton<String>(
              tooltip: 'More',
              onSelected: (v) => picked = v,
              items: const [
                AppMenuItem(value: 'edit', label: 'Edit'),
                AppMenuItem(value: 'del', label: 'Delete', destructive: true),
              ],
            ),
          ],
          body: const SizedBox(),
        ),
      );
      await t.tap(find.byTooltip('More'));
      await t.pumpAndSettle();
      final color = t.widget<Text>(find.text('Delete')).style!.color;
      final scheme = Theme.of(t.element(find.text('Delete'))).colorScheme;
      expect(color, scheme.error);
      await t.expectAccessible();
      await t.tap(find.text('Delete'));
      await t.pumpAndSettle();
      expect(picked, 'del');
      expect(find.text('Edit'), findsNothing);
    });
  });
}
