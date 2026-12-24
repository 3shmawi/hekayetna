import 'package:family_stories/core/config/app_flavor.dart';
import 'package:family_stories/core/feature_flags/feature_flags.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether elder mode exists in this build (spec 08). Dev and staging builds
/// always have it; production asks the remote flag.
final elderModeEnabledProvider = FutureProvider<bool>(
  (ref) => AppFlavor.current.isProd
      ? FeatureFlags.isEnabled(Flags.elderMode)
      : Future.value(true),
);

/// Whether this phone is in elder mode: the flag is on and a person was
/// picked. Null while the flag has not answered.
final elderActiveProvider = Provider<bool?>((ref) {
  final enabled = ref.watch(elderModeEnabledProvider).value;
  if (enabled == null) return null;
  return enabled &&
      ref.watch(settingsControllerProvider.select((s) => s.elderPersonId)) !=
          null;
});

/// The same answer for the router, which has no provider access. Set at
/// start-up and kept current by `ElderModeListener`.
abstract final class ElderMode {
  static final ValueNotifier<bool> active = ValueNotifier(false);
}
