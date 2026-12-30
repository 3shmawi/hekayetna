import 'package:family_stories/core/config/app_flavor.dart';
import 'package:family_stories/core/feature_flags/feature_flags.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the new Home (spec 11) replaces the old feed. Dev and staging
/// builds always have it; production asks the remote flag.
final homeV2EnabledProvider = FutureProvider<bool>(
  (ref) => AppFlavor.current.isProd
      ? FeatureFlags.isEnabled(Flags.homeV2, defaultValue: true)
      : Future.value(true),
);

/// The tab the shell shows (0 stories, 1 record, 2 family, 3 settings), set
/// by the shell so Home can save "last visit" when another tab opens.
final currentTabProvider = NotifierProvider<CurrentTab, int>(CurrentTab.new);

/// See [currentTabProvider].
class CurrentTab extends Notifier<int> {
  @override
  int build() => 0;

  // A setter-style method is the Notifier convention.
  // ignore: use_setters_to_change_properties
  void set(int index) => state = index;
}

/// Whether the playing story's card is on screen on Home. The shell hides
/// the mini player while it is.
final playingCardVisibleProvider = NotifierProvider<PlayingCardVisible, bool>(
  PlayingCardVisible.new,
);

/// See [playingCardVisibleProvider].
class PlayingCardVisible extends Notifier<bool> {
  @override
  bool build() => false;

  // A setter-style method is the Notifier convention.
  // ignore: use_setters_to_change_properties
  void set({required bool visible}) => state = visible;
}
