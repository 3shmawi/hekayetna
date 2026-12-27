import 'package:family_stories/features/stories/data/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/pump_app.dart';
import '../../../helpers/send_sheet.dart';

void main() {
  late SendSheetHarness h;

  setUp(() async {
    h = SendSheetHarness();
    await h.setUp();
  });

  Future<void> open(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    bool dark = false,
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = const Size(1125, 2436)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(h.app(locale: locale, dark: dark));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('declining the rules keeps the finished recording', (
    tester,
  ) async {
    h.termsRequired = true;
    await open(tester);

    await tester.tap(find.byKey(const Key('send_button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('terms_not_now')));
    await tester.tap(find.byKey(const Key('terms_not_now')));
    await tester.pumpAndSettle();

    expect(h.sent, isNull);
    expect(await h.drafts.get('d1'), isNotNull);
    // Still on the send sheet, ready to try again.
    expect(find.byKey(const Key('send_button')), findsOneWidget);
  });

  testWidgets('starts private with the suggested title and says who hears', (
    tester,
  ) async {
    await open(tester);

    expect(find.text('Send your story'), findsOneWidget);
    expect(find.text('Sitto · Dec 24'), findsOneWidget);
    expect(find.text('2:05'), findsOneWidget);
    expect(find.text('Only you can hear this'), findsOneWidget);
    await tester.expectAccessible();
  });

  testWidgets('Send with an empty title uses the suggestion, private', (
    tester,
  ) async {
    await open(tester);

    await tester.tap(find.byKey(const Key('send_button')));
    await tester.pumpAndSettle();

    expect(h.sent!.title, 'Sitto · Dec 24');
    expect(h.sent!.visibility, StoryVisibility.private);
    expect(h.sent!.narratorIds, ['p1']);
    expect(h.result, isTrue);
    expect(find.text('Send your story'), findsNothing);
  });

  testWidgets('a typed title and the family are sent', (tester) async {
    await open(tester);

    await tester.enterText(find.byType(TextField), '  Om Ali  ');
    await tester.tap(find.byKey(const Key('send_vis_family')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('send_button')));
    await tester.pumpAndSettle();

    expect(h.sent!.title, 'Om Ali');
    expect(h.sent!.visibility, StoryVisibility.family);
  });

  testWidgets('"Choose people" needs at least one', (tester) async {
    await open(tester);

    await tester.tap(find.byKey(const Key('send_vis_selected')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('send_button')));
    await tester.tap(find.byKey(const Key('send_button')));
    await tester.pumpAndSettle();

    verifyNever(() => h.queue.send(any(), any()));

    await tester.ensureVisible(find.text('Omar'));
    await tester.tap(find.text('Omar'));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('send_button')));
    await tester.tap(find.byKey(const Key('send_button')));
    await tester.pumpAndSettle();

    expect(h.sent!.recipientUserIds, ['u2']);
  });

  testWidgets('a title that is too long is refused', (tester) async {
    await open(tester);

    await tester.enterText(find.byType(TextField), 'ح' * 400);
    await tester.tap(find.byKey(const Key('send_button')));
    await tester.pumpAndSettle();

    verifyNever(() => h.queue.send(any(), any()));
  });

  for (final title in ["'; drop table stories;--", '<b>x</b>', '\u202Eabc']) {
    testWidgets('hostile text is sent as written: $title', (tester) async {
      await open(tester);

      await tester.enterText(find.byType(TextField), title);
      await tester.tap(find.byKey(const Key('send_button')));
      await tester.pumpAndSettle();

      expect(h.sent!.title, title);
    });
  }

  testWidgets('play loads the take once, then pauses', (tester) async {
    await open(tester);

    await tester.tap(find.byKey(const Key('send_play')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('send_play')));
    await tester.pumpAndSettle();

    verify(
      () => h.engine.load('/tmp/take.m4a', position: any(named: 'position')),
    ).called(1);
    verify(() => h.engine.pause()).called(1);
  });

  testWidgets('"Add more details" closes without sending', (tester) async {
    await open(tester);

    await tester.tap(find.byKey(const Key('send_more')));
    await tester.pumpAndSettle();

    expect(h.result, isFalse);
    verifyNever(() => h.queue.send(any(), any()));
  });

  testWidgets('Arabic, dark and large text', (tester) async {
    await open(tester, locale: const Locale('ar'), dark: true, textScale: 2);

    expect(find.text('ابعت حكايتك'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byKey(const Key('send_button')));
    await tester.pumpAndSettle();
  });
}
