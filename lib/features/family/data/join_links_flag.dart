import 'package:family_stories/core/config/app_flavor.dart';
import 'package:family_stories/core/feature_flags/feature_flags.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether invite links and "paste your invite" exist (spec 16, section 1).
/// Dev and staging builds always have them; production asks the remote flag.
Future<bool> joinLinksFlag() => AppFlavor.current.isProd
    ? FeatureFlags.isEnabled(Flags.joinLinks)
    : Future.value(true);

final joinLinksEnabledProvider = FutureProvider<bool>((ref) => joinLinksFlag());
