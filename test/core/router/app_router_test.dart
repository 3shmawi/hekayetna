import 'package:family_stories/core/router/app_router.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  List<GoRoute> allRoutes(List<RouteBase> routes) => [
    for (final route in routes) ...[
      if (route is GoRoute) route,
      ...allRoutes(route.routes),
    ],
  ];

  test('every route has a unique name (its analytics screen name)', () {
    final routes = allRoutes(appRouter.configuration.routes);
    expect(routes, isNotEmpty);
    final names = [for (final route in routes) route.name];
    expect(names, everyElement(isNotNull), reason: 'add name: to each GoRoute');
    expect(names.toSet().length, names.length, reason: 'names must be unique');
    for (final name in names) {
      expect(name, matches(RegExp(r'^[a-z][a-z0-9_]*$')), reason: '');
    }
  });

  test('Settings and its pages are the fourth tab, under the tab bar', () {
    final shell = appRouter.configuration.routes
        .whereType<StatefulShellRoute>()
        .single;
    expect(shell.branches, hasLength(4));
    final settings = shell.branches[3].routes.single as GoRoute;
    expect(settings.path, AppRoutes.settings);
    final pages = allRoutes(settings.routes);
    expect(
      [for (final page in pages) page.path],
      ['storage', 'export', 'reminders'],
    );
    // None of them jumps over the bar to the root navigator.
    expect(
      [for (final page in pages) page.parentNavigatorKey],
      [null, null, null],
    );
  });
}
