import 'package:family_stories/core/config/app_flavor.dart';
import 'package:family_stories/core/feature_flags/feature_flags.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether "Download our stories" exists (spec 18, section 4). Dev and
/// staging builds always have it; production asks the remote flag.
final exportArchiveEnabledProvider = FutureProvider<bool>(
  (ref) => AppFlavor.current.isProd
      ? FeatureFlags.isEnabled(Flags.exportArchive)
      : Future.value(true),
);
