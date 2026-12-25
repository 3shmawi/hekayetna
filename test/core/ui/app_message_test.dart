import 'package:family_stories/core/ui/app_message.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

void main() {
  Future<void> show(
    WidgetTester tester, {
    String? actionLabel,
    VoidCallback? onAction,
    Locale locale = const Locale('en'),
  }) async {
    await tester.pumpApp(
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showAppMessage(
              context,
              'Not saved',
              actionLabel: actionLabel,
              onAction: onAction,
            ),
            child: const Text('go'),
          ),
        ),
      ),
      locale: locale,
    );
    await tester.tap(find.text('go'));
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('without an action it is only the text', (tester) async {
    await show(tester);

    expect(find.text('Not saved'), findsOneWidget);
    expect(find.byKey(const Key('app_message_action')), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('Not saved'), findsNothing);
  });

  testWidgets('the action closes the message and calls back', (tester) async {
    var taps = 0;
    await show(tester, actionLabel: 'Retry', onAction: () => taps++);

    final size = tester.getSize(find.byKey(const Key('app_message_action')));
    expect(size.height, greaterThanOrEqualTo(48));
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(taps, 1);
    expect(find.text('Not saved'), findsNothing);
  });

  testWidgets('left alone it goes away, in Arabic too', (tester) async {
    await show(tester, actionLabel: 'Retry', locale: const Locale('ar'));
    expect(find.text('Retry'), findsOneWidget);

    await tester.pumpAndSettle();

    expect(find.text('Retry'), findsNothing);
  });
}
