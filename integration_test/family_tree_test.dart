import 'package:family_stories/core/ui/app_list.dart';
import 'package:family_stories/features/family/presentation/family_tree_canvas.dart';
import 'package:family_stories/features/family/presentation/person_sheet.dart';
import 'package:family_stories/features/recording/presentation/record_page.dart';
import 'package:family_stories/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'helpers/demo.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Specs 05 (AC-11) and 20 (AC-8), in demo mode (runs in CI on the iOS
  // simulator): open Family, zoom out, fit, tap Sitto, play all, find a
  // person, open and close their sheet, long-press Mama, Record with.
  testWidgets(
    'tree: zoom, fit, person sheet, play all, find, long-press record',
    (tester) async {
      await app.main();
      await settle(tester);
      await skipFirstLaunch(tester);
      // The Family tab opens the tree itself (no list-or-tree toggle).
      await tester.tap(find.text('Family').last);
      await settle(tester);
      expect(find.byType(FamilyTreeCanvas), findsOneWidget);
      await beat(tester);

      await tester.tap(find.byTooltip('Zoom out'));
      await settle(tester);
      await tester.tap(find.byTooltip('Show the whole family'));
      await settle(tester);
      await beat(tester);

      await tester.tap(find.textContaining('Sitto Amina').first);
      await settle(tester);
      await tester.tap(find.text('Play all'));
      await settle(tester);
      await beat(tester);

      // Find a person by name: the map moves to them.
      await tester.tap(find.byTooltip('Find a person'));
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'Sitto Amina');
      await settle(tester);
      await beat(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(AppListRow),
          matching: find.textContaining('Sitto Amina'),
        ),
      );
      await settle(tester);
      await tester.tap(find.textContaining('Sitto Amina').first);
      await settle(tester);
      expect(find.byType(PersonSheet), findsOneWidget);
      await beat(tester);
      await tester.tap(find.byTooltip('Close'));
      await settle(tester);
      expect(find.byType(PersonSheet), findsNothing);
      await tester.tap(find.byTooltip('Show the whole family'));
      await settle(tester);

      await tester.longPress(find.textContaining('Mama').first);
      await settle(tester);
      await tester.tap(find.textContaining('Record'));
      await settle(tester);
      expect(find.byType(RecordPage), findsOneWidget);
      await beat(tester, 1500);
    },
  );
}
