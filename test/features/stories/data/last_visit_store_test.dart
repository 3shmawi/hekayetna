import 'package:family_stories/features/stories/data/last_visit_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('reads null before anything is written', () async {
    SharedPreferences.setMockInitialValues({});
    final store = LastVisitStore(await SharedPreferences.getInstance());
    expect(store.read(), isNull);
  });

  test('writes and reads the time back', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = LastVisitStore(prefs);
    final at = DateTime.fromMillisecondsSinceEpoch(1765000000000);
    await store.write(at);
    expect(prefs.getInt('home_last_visit_ms'), 1765000000000);
    expect(LastVisitStore(prefs).read(), at);
  });
}
