import 'package:family_stories/core/config/app_flavor.dart';
import 'package:family_stories/core/feature_flags/feature_flags.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether remembrance pages, the anniversary card and the exact dates show
/// (spec 09). Dev and staging builds always have them; production asks the
/// remote flag, off until the owner approved the copy.
final remembranceEnabledProvider = FutureProvider<bool>(
  (ref) => AppFlavor.current.isProd
      ? FeatureFlags.isEnabled(Flags.remembrance)
      : Future.value(true),
);
