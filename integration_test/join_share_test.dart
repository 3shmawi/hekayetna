import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/app_shell.dart';
import 'package:family_stories/bootstrap.dart';
import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/core/router/app_redirect.dart';
import 'package:family_stories/core/router/app_router.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/features/auth/data/email_code_flag.dart';
import 'package:family_stories/features/family/data/demo_family_repository.dart';
import 'package:family_stories/features/family/data/join_links_flag.dart';
import 'package:family_stories/features/family/data/pending_join.dart';
import 'package:family_stories/features/family/presentation/invite_page.dart';
import 'package:family_stories/features/family/presentation/join_screen.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/demo_story_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'helpers/demo.dart';
import 'helpers/fake_code_auth.dart';

/// Spec 16, sections 1 and 2, in demo mode: paste an invite, sign in with an
/// emailed code, join, then People & members and its Invite page.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('paste an invite, sign in with a code, join', (tester) async {
    await restoringErrorHandlers(() async {
      addTearDown(() {
        demoModeSignedInOverride = null;
        Auth.user.value = null;
      });
      await bootstrap(
        () => ProviderScope(
          overrides: [
            emailCodeEnabledProvider.overrideWith((ref) async => true),
            joinLinksEnabledProvider.overrideWith((ref) async => true),
            remoteStoryRepositoryProvider.overrideWithValue(
              DemoStoryRepository(),
            ),
            remoteFamilyRepositoryProvider.overrideWithValue(
              DemoFamilyRepository(),
            ),
          ],
          child: Consumer(
            builder: (context, ref, _) =>
                AppShell(settings: ref.watch(settingsControllerProvider)),
          ),
        ),
      );
      // Signed out for real, and no backend: codes go to the fake.
      Auth.service = FakeCodeAuth();
      Auth.user.value = null;
      demoModeSignedInOverride = false;
      PendingJoin.enabled = true;
      PendingJoin.clear();
      await settle(tester);
      await skipFirstLaunch(tester);
      appRouter.go(AppRoutes.signIn);

      Future<void> tap(String key) async {
        final button = find.byKey(Key(key));
        await waitFor(tester, button);
        await tester.ensureVisible(button);
        await settle(tester);
        await tester.tap(button);
        await settle(tester);
      }

      Future<void> type(String key, String text) async {
        final field = find.byKey(Key(key));
        await waitFor(tester, field);
        await tester.ensureVisible(field);
        await settle(tester);
        await tester.enterText(field, text);
        await settle(tester);
      }

      await beat(tester);
      await tap('sign_in_invite');
      await type(
        'invite_text',
        'Join our family on Hekayetna. Invite code: 7K4-QM9X',
      );
      await beat(tester);
      await tap('invite_continue');
      expect(find.byKey(const Key('sign_in_invite_saved')), findsOneWidget);
      await beat(tester, 1500);

      await type('email_code_email', 'nour@example.com');
      await beat(tester);
      await tap('email_code_send');
      await beat(tester, 1500);
      await type('email_code_field', '123456');

      await waitFor(tester, find.byType(JoinScreen));
      await beat(tester, 1500);
      await tester.tap(find.text('Join'));
      await settle(tester);
      expect(PendingJoin.code, isNull);
      await beat(tester);

      appRouter.go(AppRoutes.familyManage);
      await settle(tester);
      await beat(tester, 1500);
      await tap('people_invite');
      await waitFor(tester, find.byType(InvitePage));
      await beat(tester, 1500);
      await tap('invite_show_qr');
      await beat(tester, 1500);
      expect(tester.takeException(), isNull);
    });
  });
}
