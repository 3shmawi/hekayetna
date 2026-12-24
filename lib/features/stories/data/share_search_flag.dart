import 'package:family_stories/core/config/app_flavor.dart';
import 'package:family_stories/core/feature_flags/feature_flags.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether "share with care" and grouped search exist (spec 16, sections 3
/// and 4). Dev and staging builds always have them; production asks the
/// remote flag.
final shareAndSearchEnabledProvider = FutureProvider<bool>(
  (ref) => AppFlavor.current.isProd
      ? FeatureFlags.isEnabled(Flags.shareAndSearch)
      : Future.value(true),
);
