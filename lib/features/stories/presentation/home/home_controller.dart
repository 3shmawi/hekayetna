import 'dart:async';

import 'package:family_stories/features/stories/data/last_visit_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Override in tests with a store over mock preferences.
final lastVisitStoreProvider = FutureProvider<LastVisitStore>(
  (ref) async => LastVisitStore(await SharedPreferences.getInstance()),
);

/// Override in tests to move time forward.
final homeClockProvider = Provider<DateTime Function()>((_) => DateTime.now);

/// The last-visit time Home shows "new" against.
///
/// The value is read once when Home opens and kept for the session, so a
/// card does not stop being new while you look at it. `markLeft` stores the
/// current time for the next visit.
final homeVisitProvider = NotifierProvider<HomeVisitController, HomeVisit>(
  HomeVisitController.new,
);

/// The state of [HomeVisitController].
class HomeVisit {
  const HomeVisit({this.loaded = false, this.lastVisit});

  /// The store has been read (so `null` really means a first visit).
  final bool loaded;

  /// When Home was last left, as read at the start of the session.
  final DateTime? lastVisit;
}

/// See [homeVisitProvider].
class HomeVisitController extends Notifier<HomeVisit> {
  /// The session's last-visit time (`null` on a first visit or before load).
  DateTime? get sessionLastVisit => state.lastVisit;

  @override
  HomeVisit build() {
    unawaited(_load());
    return const HomeVisit();
  }

  Future<void> _load() async {
    try {
      final store = await ref.read(lastVisitStoreProvider.future);
      state = HomeVisit(loaded: true, lastVisit: store.read());
    } on Object {
      // No storage: treat it as a first visit (nothing is new).
      state = const HomeVisit(loaded: true);
    }
  }

  /// Home is entered again (back from another tab or from the background):
  /// read the stored time afresh, so what arrived while away is new.
  Future<void> reload() => _load();

  /// Home was left (page closed, other tab, app in the background): the
  /// next visit counts stories created after now as new. The session value
  /// stays as it is.
  Future<void> markLeft() async {
    try {
      final store = await ref.read(lastVisitStoreProvider.future);
      await store.write(ref.read(homeClockProvider)());
    } on Object {
      // Nothing to save to: the next visit just has nothing new.
    }
  }
}
