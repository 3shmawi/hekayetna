import 'package:drift/native.dart';
import 'package:family_stories/core/local_db/local_database.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/features/memories/data/memory_feedback_store.dart';
import 'package:family_stories/features/memories/domain/memory.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final at = DateTime.utc(2026, 12, 21);

  Future<void> check(MemoryFeedbackStore store) async {
    await store.hide('on_this_day:s1', at);
    await store.hide('on_this_day:s1', at);
    await store.fewer(MemoryKind.birthday, at);

    final read = await store.read();

    expect(read.hidden, {'on_this_day:s1'});
    expect(read.fewer, {MemoryKind.birthday: at});
  }

  test('database: remembers, and forgets at sign-out', () async {
    final local = LocalStore(LocalDatabase(NativeDatabase.memory()));
    addTearDown(local.close);
    final store = DriftMemoryFeedbackStore(local.database);
    await check(store);

    await local.wipe();

    expect((await store.read()).hidden, isEmpty);
  });

  test('database: leaving the family forgets it too', () async {
    final local = LocalStore(LocalDatabase(NativeDatabase.memory()));
    addTearDown(local.close);
    final store = DriftMemoryFeedbackStore(local.database);
    await store.hide('not_heard:s1', at);

    await local.applyNoSpace();

    expect((await store.read()).hidden, isEmpty);
  });

  test('preferences: remembers, and can be cleared', () async {
    SharedPreferences.setMockInitialValues({});
    final store = PrefsMemoryFeedbackStore();
    await check(store);

    await store.clear();

    final read = await store.read();
    expect(read.hidden, isEmpty);
    expect(read.fewer, isEmpty);
  });
}
