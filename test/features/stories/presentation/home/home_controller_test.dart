import 'package:family_stories/features/stories/data/last_visit_store.dart';
import 'package:family_stories/features/stories/presentation/home/home_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('reads the last visit once and keeps it; markLeft writes now', () async {
    final first = DateTime(2026, 12, 5, 8);
    SharedPreferences.setMockInitialValues({
      'home_last_visit_ms': first.millisecondsSinceEpoch,
    });
    final prefs = await SharedPreferences.getInstance();
    var now = DateTime(2026, 12, 6, 9);
    final container = ProviderContainer(
      overrides: [
        lastVisitStoreProvider.overrideWith((_) => LastVisitStore(prefs)),
        homeClockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);

    container.listen(homeVisitProvider, (_, _) {});
    await container.read(lastVisitStoreProvider.future);
    await Future<void>.delayed(Duration.zero);
    final controller = container.read(homeVisitProvider.notifier);
    expect(container.read(homeVisitProvider).loaded, isTrue);
    expect(controller.sessionLastVisit, first);

    // Leaving writes the clock but the session value does not move.
    await controller.markLeft();
    expect(LastVisitStore(prefs).read(), now);
    expect(controller.sessionLastVisit, first);

    now = DateTime(2026, 12, 6, 12);
    await controller.markLeft();
    expect(LastVisitStore(prefs).read(), now);
    expect(controller.sessionLastVisit, first);
  });

  test('a first visit has no session value', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        lastVisitStoreProvider.overrideWith((_) => LastVisitStore(prefs)),
      ],
    );
    addTearDown(container.dispose);
    container.listen(homeVisitProvider, (_, _) {});
    await container.read(lastVisitStoreProvider.future);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(homeVisitProvider).loaded, isTrue);
    expect(container.read(homeVisitProvider.notifier).sessionLastVisit, isNull);
  });

  test('reload picks up the time saved when Home was left', () async {
    final first = DateTime(2026, 12, 5, 8);
    SharedPreferences.setMockInitialValues({
      'home_last_visit_ms': first.millisecondsSinceEpoch,
    });
    final prefs = await SharedPreferences.getInstance();
    final left = DateTime(2026, 12, 6, 9);
    final container = ProviderContainer(
      overrides: [
        lastVisitStoreProvider.overrideWith((_) => LastVisitStore(prefs)),
        homeClockProvider.overrideWithValue(() => left),
      ],
    );
    addTearDown(container.dispose);
    container.listen(homeVisitProvider, (_, _) {});
    await container.read(lastVisitStoreProvider.future);
    await Future<void>.delayed(Duration.zero);
    final controller = container.read(homeVisitProvider.notifier);
    await controller.markLeft();
    await controller.reload();
    expect(controller.sessionLastVisit, left);
  });
}
