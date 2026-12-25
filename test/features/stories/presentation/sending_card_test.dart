import 'package:family_stories/core/media/transfer_queue.dart';
import 'package:family_stories/core/media/transfer_store.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/stories/presentation/sending_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_app.dart';

/// The card while its story is being sent (spec 13).
void main() {
  // Built inside the app: the theme needs ScreenUtil.
  Widget card(CardSending? sending, {bool dark = false}) => Builder(
    builder: (context) => Theme(
      data: dark ? AppTheme.dark : AppTheme.light,
      child: Scaffold(
        body: SingleChildScrollView(
          child: HomeStoryCard(
            title: 'Om Ali',
            narratorName: 'Sitto',
            subtitle: 'Today',
            durationSeconds: 90,
            heights: List.filled(40, 0.5),
            people: const [],
            onPlay: () {},
            onOpen: () {},
            onMore: () {},
            onLongPress: () {},
            sending: sending,
          ),
        ),
      ),
    ),
  );

  final ring = find.byKey(const Key('sending_ring'));

  testWidgets('no send, no line and no ring', (tester) async {
    await tester.pumpApp(card(null));

    expect(find.byType(SendingLine), findsNothing);
    expect(ring, findsNothing);
  });

  testWidgets('preparing spins a ring round play', (tester) async {
    await tester.pumpApp(card(const CardSending(SendingPhase.preparing)));

    expect(find.text('Preparing'), findsOneWidget);
    expect(tester.widget<CircularProgressIndicator>(ring).value, isNull);
  });

  testWidgets('nothing spins with Reduce Motion', (tester) async {
    await tester.pumpApp(
      withReducedMotion(card(const CardSending(SendingPhase.preparing))),
    );

    await tester.pumpAndSettle();
    await tester.expectAccessible();
  });

  for (final (locale, dark, text) in [
    (const Locale('en'), false, 'Sending · 40%'),
    (const Locale('ar'), true, 'بتتبعت · ٤٠٪'),
  ]) {
    testWidgets('sending shows how far: $text', (tester) async {
      await tester.pumpApp(
        card(
          const CardSending(SendingPhase.sending, progress: 0.4),
          dark: dark,
        ),
        locale: locale,
      );

      expect(find.text(text), findsOneWidget);
      expect(tester.widget<CircularProgressIndicator>(ring).value, 0.4);
    });
  }

  testWidgets('waiting for the internet', (tester) async {
    await tester.pumpApp(card(const CardSending(SendingPhase.waiting)));

    expect(find.text("Will send when you're online"), findsOneWidget);
    expect(ring, findsNothing);
    await tester.expectAccessible();
  });

  for (final dark in [false, true]) {
    testWidgets('failed offers "Try again", dark: $dark', (tester) async {
      var retries = 0;
      await tester.pumpApp(
        card(
          CardSending(SendingPhase.failed, onRetry: () => retries++),
          dark: dark,
        ),
      );

      await tester.tap(find.text('Try again'));

      expect(retries, 1);
      expect(find.text("Couldn't send"), findsOneWidget);
      await tester.expectAccessible();
    });
  }

  testWidgets('failed fits a narrow phone at large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpApp(
      card(CardSending(SendingPhase.failed, onRetry: () {})),
      locale: const Locale('ar'),
    );
    tester.view.physicalSize = const Size(960, 2436);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('"Sent" fades after two seconds', (tester) async {
    await tester.pumpApp(card(const CardSending(SendingPhase.sent)));
    AnimatedOpacity fade() =>
        tester.widget(find.byKey(const Key('sending_sent')));
    expect(fade().opacity, 1);

    await tester.pump(const Duration(seconds: 2));

    expect(fade().opacity, 0);
    await tester.pumpAndSettle();
  });

  test('every stage has a card state', () {
    void retry() {}
    SendingPhase? phase(TransferStage s) =>
        cardSending(TransferState(s), retry)?.phase;

    expect(cardSending(null, retry), isNull);
    expect(
      [for (final s in TransferStage.values) phase(s)],
      [
        SendingPhase.preparing, // queued
        SendingPhase.preparing, // compressing
        SendingPhase.preparing, // ready
        SendingPhase.sending, // uploading
        SendingPhase.sending, // uploaded
        SendingPhase.sending, // savingRow
        SendingPhase.sent, // done
        SendingPhase.waiting,
        SendingPhase.failed,
      ],
    );
  });
}
