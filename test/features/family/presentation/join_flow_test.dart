import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/app_shell.dart';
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
import 'package:family_stories/features/recording/data/memory_draft_store.dart';
import 'package:family_stories/features/settings/data/settings_repository.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/demo_story_repository.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../integration_test/helpers/demo.dart';
import '../../../../integration_test/helpers/fake_code_auth.dart';
import '../../../helpers/elder.dart';

/// The integration flow (integration_test/join_share_test.dart) without a
/// device, through the real router.
void main() {
  testWidgets('paste an invite, sign in with a code, join', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    Auth.service = FakeCodeAuth();
    Auth.user.value = null;
    demoModeSignedInOverride = false;
    PendingJoin.load(prefs, enabled: true);
    addTearDown(() {
      Auth.service = const UnconfiguredAuthService();
      Auth.user.value = null;
      demoModeSignedInOverride = null;
      PendingJoin.reset();
    });
    tester.view
      ..physicalSize = const Size(1125, 2436)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    appRouter.go('/stories');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          draftStoreProvider.overrideWithValue(MemoryDraftStore()),
          settingsRepositoryProvider.overrideWithValue(
            SettingsRepository(prefs),
          ),
          audioEngineProvider.overrideWithValue(ElderEngine()),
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
    await settle(tester);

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

    await tap('sign_in_invite');
    await type(
      'invite_text',
      'Join our family on Hekayetna. Invite code: 7K4-QM9X',
    );
    await tap('invite_continue');
    expect(find.byKey(const Key('sign_in_invite_saved')), findsOneWidget);

    await type('email_code_email', 'nour@example.com');
    await tap('email_code_send');
    await type('email_code_field', '123456');

    await waitFor(tester, find.byType(JoinScreen));
    await tester.tap(find.text('Join'));
    await settle(tester);
    expect(PendingJoin.code, isNull);

    appRouter.go(AppRoutes.familyManage);
    await tap('people_invite');
    await waitFor(tester, find.byType(InvitePage));
    await tap('invite_show_qr');
    expect(tester.takeException(), isNull);
  });
}
