import 'package:shared_preferences/shared_preferences.dart';

/// Stories heard to the end on the elder screens, on this phone only. Used
/// with the listening table when that exists (spec 14), alone otherwise.
class ElderHeardStore {
  const ElderHeardStore(this._prefs);

  static const key = 'elder_heard_ids';

  final SharedPreferences _prefs;

  Set<String> read() => {...?_prefs.getStringList(key)};

  Future<void> add(String storyId) =>
      _prefs.setStringList(key, [...read()..add(storyId)]);

  Future<void> clear() => _prefs.remove(key);
}
