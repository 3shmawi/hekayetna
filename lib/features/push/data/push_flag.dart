import 'package:family_stories/core/config/app_flavor.dart';
import 'package:family_stories/core/feature_flags/feature_flags.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether push notifications exist. Dev and staging builds always have them
/// (given a push service); production asks the remote flag.
final pushEnabledProvider = FutureProvider<bool>(
  (ref) => AppFlavor.current.isProd
      ? FeatureFlags.isEnabled(Flags.push)
      : Future.value(true),
);
