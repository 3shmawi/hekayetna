import 'package:family_stories/core/feature_flags/feature_flags.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether any question entry point shows. On by default (also offline and
/// in demo mode); a remote `interview_prompts = false` in PostHog turns it
/// off (spec 07, AC-7).
final interviewPromptsEnabledProvider = FutureProvider<bool>(
  (ref) => FeatureFlags.isEnabled(Flags.interviewPrompts, defaultValue: true),
);
