import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// True when recording a demo video (`--dart-define=DEMO=true`).
const isDemo = bool.fromEnvironment('DEMO');

/// A short pause between steps so a recorded demo is easy to follow.
/// Does nothing in normal test runs, so CI stays fast.
Future<void> beat(WidgetTester tester, [int milliseconds = 900]) async {
  if (!isDemo) return;
  await tester.pump(Duration(milliseconds: milliseconds));
  await Future<void>.delayed(Duration(milliseconds: milliseconds));
}

/// Lets the screen finish what it is doing: pumps until no frame is waiting,
/// or for [atMost]. Use it instead of `pumpAndSettle`, which waits for ever
/// (10 minutes on a device) on Home, where the Record button's ring breathes
/// without end.
Future<void> settle(
  WidgetTester tester, {
  Duration atMost = const Duration(seconds: 2),
}) async {
  const step = Duration(milliseconds: 100);
  var waited = Duration.zero;
  do {
    await tester.pump(step);
    waited += step;
  } while (tester.binding.hasScheduledFrame && waited < atMost);
}

/// Pumps until [finder] is on screen, for start-up and slow simulators.
/// Fails with a normal "not found" when it never comes.
Future<void> waitFor(
  WidgetTester tester,
  Finder finder, {
  Duration atMost = const Duration(seconds: 30),
}) async {
  const step = Duration(milliseconds: 100);
  var waited = Duration.zero;
  while (finder.evaluate().isEmpty && waited < atMost) {
    await tester.pump(step);
    waited += step;
  }
  expect(finder, findsWidgets);
}

/// Scrolls [list] to [finder], then taps it.
/// `scrollUntilVisible` and `dragUntilVisible` end with a jump that no frame
/// has drawn yet, so a tap right after them lands on the old position, which
/// can be below the screen.
Future<void> scrollToAndTap(
  WidgetTester tester,
  Finder finder, {
  required Finder list,
}) async {
  await tester.dragUntilVisible(finder, list, const Offset(0, -120));
  await settle(tester);
  await tester.tap(finder);
  await settle(tester);
}

/// Gets past first-launch screens so every flow starts on home: the
/// welcome step (onboarding step 0 has only a start button), the
/// onboarding pages' skip button, and the usage-data question (only
/// shown when the env file has an analytics key). Call it right after
/// `app.main()` + [settle].
Future<void> skipFirstLaunch(WidgetTester tester) async {
  for (final key in ['onboarding_next', 'onboarding_skip', 'consent_deny']) {
    final button = find.byKey(Key(key));
    if (button.evaluate().isEmpty) continue;
    await tester.ensureVisible(button);
    await settle(tester);
    await tester.tap(button);
    await settle(tester);
  }
}

/// Runs [body] and always puts the test binding's error handlers back
/// afterwards, even when [body] fails. The app's error monitoring replaces
/// `FlutterError.onError` and `PlatformDispatcher.onError`; if a failing
/// test left them replaced, the binding asserted and the harness waited
/// instead of reporting the failure. The failure itself still propagates.
Future<void> restoringErrorHandlers(Future<void> Function() body) async {
  final originalOnError = FlutterError.onError;
  final originalPlatformOnError = PlatformDispatcher.instance.onError;
  try {
    await body();
  } finally {
    FlutterError.onError = originalOnError;
    PlatformDispatcher.instance.onError = originalPlatformOnError;
  }
}
