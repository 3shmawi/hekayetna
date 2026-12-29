import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/stories/presentation/home/widgets/home_loading_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/pump_app.dart';

void main() {
  for (final locale in const [Locale('en'), Locale('ar')]) {
    testWidgets('${locale.languageCode}: a shimmer, not a spinner', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpApp(
        withReducedMotion(const HomeLoadingView()),
        locale: locale,
      );
      await tester.pumpAndSettle();
      expect(find.byType(Shimmer), findsWidgets);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      final l10n = locale.languageCode == 'ar' ? l10nAr : l10nEn;
      expect(find.bySemanticsLabel(l10n.loading), findsOneWidget);
      await tester.expectAccessible();
      handle.dispose();
    });
  }
}
