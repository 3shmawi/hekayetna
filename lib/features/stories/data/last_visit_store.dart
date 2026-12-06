import 'package:shared_preferences/shared_preferences.dart';

/// When the member last left Home, kept on the device only. Stories created
/// after this time are "new since your last visit" (spec 11).
class LastVisitStore {
  const LastVisitStore(this._prefs);

  static const key = 'home_last_visit_ms';

  final SharedPreferences _prefs;

  /// The last time Home was left, or `null` on the first visit.
  DateTime? read() {
    final ms = _prefs.getInt(key);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> write(DateTime time) =>
      _prefs.setInt(key, time.millisecondsSinceEpoch);
}
