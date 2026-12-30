import 'package:family_stories/core/analytics/analytics.dart';
import 'package:posthog_flutter/posthog_flutter.dart';

/// Remote feature flags (PostHog). Turn features on/off, or roll them out to
/// a percentage of users, from the PostHog dashboard — no release needed.
///
/// Keep flag names in [Flags] so they're easy to find and remove later.
abstract final class FeatureFlags {
  /// [defaultValue] applies when PostHog is off (demo, offline, no key) or
  /// has no value for [flag]; a remote `false` still turns it off.
  static Future<bool> isEnabled(
    String flag, {
    bool defaultValue = false,
  }) async {
    if (!Analytics.isEnabled) return defaultValue;
    try {
      final value = await Posthog().getFeatureFlag(flag);
      if (value == null) return defaultValue;
      if (value is bool) return value;
      return true; // a multivariate variant key means the flag is on
    } on Object {
      return defaultValue;
    }
  }

  static Future<void> reload() async {
    if (!Analytics.isEnabled) return;
    await Posthog().reloadFeatureFlags();
  }
}

/// All feature flag keys used by the app.
abstract final class Flags {
  static const example = 'example_flag';

  /// Ask for a store rating (core/review/review_prompt.dart). Off until you
  /// create the flag in PostHog and turn it on.
  static const reviewPrompt = 'review_prompt';

  /// The family map (specs 05 and 20). On for everyone; the owner can switch
  /// it off from PostHog (kill switch) by setting the flag to false. The
  /// switch reaches only people who allowed usage data.
  static const familyTreeGraph = 'family_tree_graph';

  /// Questions to ask, the question of the week and the prompt card
  /// (spec 07). On for everyone; the owner can switch it off from PostHog
  /// (kill switch) by setting the flag to false.
  static const interviewPrompts = 'interview_prompts';

  /// The new Home (spec 11): glass story cards, people rail, quick menu and
  /// the floating tab bar. On for everyone; the owner can switch it off from
  /// PostHog (kill switch) by setting the flag to false. The switch reaches
  /// only people who allowed usage data.
  static const homeV2 = 'home_v2';

  /// Stories kept on the phone for offline listening (spec 14). On for
  /// everyone; the owner can switch it off from PostHog (kill switch) by
  /// setting the flag to false. The switch reaches only people who allowed
  /// usage data. Needs the on-device database.
  static const audioCache = 'audio_cache';

  /// Stories and family are read from the on-device database and synced
  /// (spec 12). On for everyone; the owner can switch it off from PostHog
  /// (kill switch) by setting the flag to false. The switch reaches only
  /// people who allowed usage data. Read once at start-up.
  static const localFirst = 'local_first';

  /// Send in one tap: stories are compressed on the phone and uploaded in
  /// the background (spec 13). Needs `local_first`. On in dev and staging;
  /// the owner turns it on in production from the PostHog dashboard. Read
  /// once at start-up.
  static const fastSend = 'fast_send';

  /// Remembrance pages and the anniversary card for family who passed
  /// (spec 09). On in dev and staging; the owner turns it on in production
  /// from the PostHog dashboard after reviewing the copy.
  static const remembrance = 'remembrance';

  /// Elder mode (spec 08): two big buttons on a grandparent's own phone. On
  /// in dev and staging; the owner turns it on in production from the
  /// PostHog dashboard after reviewing the copy.
  static const elderMode = 'elder_mode';

  /// The memories row on Home and the gentle reminders (spec 15). On in dev
  /// and staging; the owner turns it on in production from the PostHog
  /// dashboard after reviewing the copy.
  static const memories = 'memories';

  /// Audience icons, "joined, share?" and grouped search with recent
  /// searches (spec 16, sections 3 and 4). On in dev and staging.
  static const shareAndSearch = 'share_and_search';

  /// Settings › Download our stories (spec 18, section 4): a ZIP of every
  /// story the member can hear. On in dev and staging; the owner turns it on
  /// in production from the PostHog dashboard after reviewing the copy.
  static const exportArchive = 'export_archive';

  /// Sign in with a 6-digit code sent by email (spec 16, section 2). On in
  /// dev and staging; the owner turns it on in production from the PostHog
  /// dashboard after the Supabase email templates carry the code.
  static const emailCode = 'email_code';

  /// Invite links and "paste your invite" (spec 16, section 1). On for
  /// everyone (spec 21): a kill switch, like [familyTreeGraph]. Setting it to
  /// false in PostHog reaches only people who allowed usage data.
  static const joinLinks = 'join_links';

  /// "A new story was shared with you" (spec 17). On in dev and staging; the
  /// owner turns it on in production from the PostHog dashboard after the
  /// Firebase and APNs setup (docs/release.md).
  static const push = 'push';

  /// The words of stories (spec 10). On in dev and staging; off in production
  /// until the owner has chosen a transcription service and turns it on.
  static const transcripts = 'transcripts';
}
