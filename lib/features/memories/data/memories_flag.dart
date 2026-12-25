import 'package:family_stories/core/config/app_flavor.dart';
import 'package:family_stories/core/feature_flags/feature_flags.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the memories row and the reminders exist (spec 15). Dev and
/// staging builds always have them; production asks the remote flag.
final memoriesEnabledProvider = FutureProvider<bool>(
  (ref) => AppFlavor.current.isProd
      ? FeatureFlags.isEnabled(Flags.memories)
      : Future.value(true),
);
