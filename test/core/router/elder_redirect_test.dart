import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/core/router/app_redirect.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/router/elder_redirect.dart';
import 'package:family_stories/features/elder/data/elder_mode.dart';
import 'package:family_stories/features/onboarding/data/onboarding.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every path the router knows, plus nested and crafted ones.
final paths = <String>[
  '/',
  AppRoutes.stories,
  AppRoutes.search,
  AppRoutes.storyDetail('s1'),
  AppRoutes.record,
  '/record/continue',
  AppRoutes.recordNewStory('d1'),
  AppRoutes.family,
  AppRoutes.familyManage,
  AppRoutes.invite,
  AppRoutes.personDetail('p1'),
  AppRoutes.settings,
  AppRoutes.storage,
  AppRoutes.signIn,
  AppRoutes.account,
  AppRoutes.newPassword,
  AppRoutes.welcome,
  AppRoutes.joinWith('7K4QM9X'),
  AppRoutes.prompts,
  AppRoutes.elderHome,
  AppRoutes.elderListen,
  AppRoutes.elderRecord,
  '/easy/',
  '/easy/settings',
  '/easy/listen/x',
  '/easygoing',
  '/nope',
];

void main() {
  group('elderRedirect', () {
    test('mode on: only the elder and system screens open', () {
      // Arrange
      const allowed = {
        AppRoutes.elderHome,
        AppRoutes.elderListen,
        AppRoutes.elderRecord,
        AppRoutes.signIn,
        AppRoutes.newPassword,
        AppRoutes.welcome,
      };
      for (final path in paths) {
        // Act
        final to = elderRedirect(Uri.parse(path), active: true);
        // Assert
        expect(
          to,
          allowed.contains(path) ? isNull : AppRoutes.elderHome,
          reason: path,
        );
      }
    });

    test('mode off: the elder screens go home, the rest stays', () {
      for (final path in paths) {
        final to = elderRedirect(Uri.parse(path), active: false);
        expect(
          to,
          path == '/easy' || path.startsWith('/easy/')
              ? AppRoutes.home
              : isNull,
          reason: path,
        );
      }
    });
  });

  group('appRedirect with every state', () {
    tearDown(() {
      demoModeSignedInOverride = null;
      ElderMode.active.value = false;
      Auth.user.value = null;
      Auth.passwordRecovery.value = false;
      Onboarding.seen.value = true;
    });

    test('never loops', () {
      demoModeSignedInOverride = false;
      for (var bits = 0; bits < 16; bits++) {
        Onboarding.seen.value = bits & 1 == 0;
        Auth.user.value = bits & 2 == 0 ? null : const AppUser(id: 'u');
        Auth.passwordRecovery.value = bits & 4 != 0;
        ElderMode.active.value = bits & 8 != 0;
        for (final path in paths) {
          // Follow the redirects the way the router does.
          var uri = Uri.parse(path);
          final seen = <String>{uri.toString()};
          for (var next = appRedirect(uri); next != null;) {
            expect(seen.add(next), isTrue, reason: 'state $bits, $path: $seen');
            uri = Uri.parse(next);
            next = appRedirect(uri);
          }
        }
      }
    });

    test('signed out with the mode on lands on sign-in', () {
      demoModeSignedInOverride = false;
      ElderMode.active.value = true;
      expect(
        appRedirect(Uri.parse('/easy/listen')),
        startsWith('/sign-in?from='),
      );
    });
  });
}
