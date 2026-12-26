import 'package:family_stories/core/config/app_flavor.dart';
import 'package:family_stories/core/feature_flags/feature_flags.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether sign-in starts with an emailed code (spec 16, section 2). Dev and
/// staging builds always do; production asks the remote flag.
final emailCodeEnabledProvider = FutureProvider<bool>(
  (ref) => AppFlavor.current.isProd
      ? FeatureFlags.isEnabled(Flags.emailCode)
      : Future.value(true),
);
