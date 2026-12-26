import 'package:family_stories/core/config/app_flavor.dart';
import 'package:family_stories/core/feature_flags/feature_flags.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the words of stories exist in the app (spec 10). Dev and staging
/// builds always have them; production asks the remote flag, off by default.
/// The server and the family owner decide separately whether any are made.
final transcriptsEnabledProvider = FutureProvider<bool>(
  (ref) => AppFlavor.current.isProd
      ? FeatureFlags.isEnabled(Flags.transcripts)
      : Future.value(true),
);
