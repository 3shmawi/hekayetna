import 'package:family_stories/features/stories/data/story_search.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How many recent searches are kept.
const int kRecentSearchesMax = 8;

/// [recents] (newest first) with [query] on top. Spellings that search the
/// same are one entry; a query with nothing to search is ignored.
List<String> addRecentSearch(List<String> recents, String query) {
  final needle = normalizeForSearch(query);
  if (needle.isEmpty) return recents;
  final shown = tidyQuery(query);
  return [
    shown,
    for (final r in recents)
      if (normalizeForSearch(r) != needle) r,
  ].take(kRecentSearchesMax).toList();
}

/// Recent searches, on this phone only. They are personal: never sent to
/// analytics or logged, and cleared at sign-out.
class RecentSearchesStore {
  RecentSearchesStore([Future<SharedPreferences> Function()? preferences])
    : _preferences = preferences ?? SharedPreferences.getInstance;

  static const key = 'search.recent';

  final Future<SharedPreferences> Function() _preferences;

  Future<List<String>> read() async =>
      (await _preferences()).getStringList(key) ?? const [];

  Future<List<String>> add(String query) async =>
      await _write(addRecentSearch(await read(), query));

  Future<List<String>> remove(String query) async => await _write([
    for (final r in await read())
      if (r != query) r,
  ]);

  Future<void> clear() async {
    await (await _preferences()).remove(key);
  }

  Future<List<String>> _write(List<String> recents) async {
    await (await _preferences()).setStringList(key, recents);
    return recents;
  }
}
