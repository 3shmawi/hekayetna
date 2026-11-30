import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Keeps the screen on while something long-running needs it (a recording).
/// An interface so tests never touch the platform.
abstract class ScreenAwake {
  /// Turns the keep-awake on or off. Never throws.
  Future<void> set({required bool enabled});
}

/// Real implementation via `wakelock_plus`.
class WakelockScreenAwake implements ScreenAwake {
  const WakelockScreenAwake();

  @override
  Future<void> set({required bool enabled}) async {
    try {
      await (enabled ? WakelockPlus.enable() : WakelockPlus.disable());
    } on Object catch (error, stack) {
      // Keeping the screen on is a comfort; recording must not depend on it.
      await Monitoring.captureException(error, stack);
    }
  }
}

/// Test double: remembers every call.
class FakeScreenAwake implements ScreenAwake {
  final calls = <bool>[];

  bool get enabled => calls.isNotEmpty && calls.last;

  @override
  Future<void> set({required bool enabled}) async => calls.add(enabled);
}
