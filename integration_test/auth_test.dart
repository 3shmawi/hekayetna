import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/features/auth/presentation/sign_in_view.dart';
import 'package:family_stories/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'helpers/demo.dart';

/// Settings → Account → the sign-in screen, and the form's checks. Signing
/// in for real needs the backend in the env file; this flow doesn't.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('opens sign-in from settings and checks the email', (
    tester,
  ) async {
    await restoringErrorHandlers(() async {
      debugPrint('[it] before app.main');
      await app.main();
      debugPrint('[it] app.main returned');
      await settle(tester);
      debugPrint('[it] first settle done');
      await skipFirstLaunch(tester);
      await beat(tester);

      // The tab bar's Settings (home_v2 is on in dev builds).
      await waitFor(tester, find.text('Settings'));
      await tester.tap(find.text('Settings'));
      await settle(tester);
      await beat(tester);

      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_account')),
        200,
      );
      await tester.tap(find.byKey(const Key('settings_account')));
      await settle(tester);
      // Dev builds start with an emailed code (flag `email_code`).
      final usePassword = find.byKey(const Key('email_code_password'));
      if (usePassword.evaluate().isNotEmpty) {
        await tester.ensureVisible(usePassword);
        await settle(tester);
        await tester.tap(usePassword);
        await settle(tester);
      }
      // Diagnostic: what is on screen if the sign-in view is missing.
      if (find.byType(SignInView).evaluate().isEmpty) {
        final texts = tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
            .where((t) => t.isNotEmpty)
            .take(25)
            .toList();
        final user = Auth.user.value;
        debugPrint('[it] no SignInView; user=$user; texts=$texts');
      }
      expect(find.byType(SignInView), findsOneWidget);
      await beat(tester);

      await tester.enterText(
        find.byKey(const Key('sign_in_email')),
        'not-an-email',
      );
      await beat(tester);
      // The form is a lazy list: with the keyboard up the button can be
      // below the built area, so scroll to it before tapping.
      await tester.dragUntilVisible(
        find.byKey(const Key('sign_in_submit')),
        find.byType(ListView).first,
        const Offset(0, -120),
      );
      await tester.tap(find.byKey(const Key('sign_in_submit')));
      await settle(tester);
      expect(find.byKey(const Key('sign_in_email')), findsOneWidget);
      await beat(tester, 1500);
    });
  });
}
