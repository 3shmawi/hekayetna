import 'dart:io';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/app_shell.dart';
import 'package:family_stories/app/transfer_providers.dart';
import 'package:family_stories/bootstrap.dart';
import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/features/elder/data/elder_mode.dart';
import 'package:family_stories/features/elder/presentation/elder_home_view.dart';
import 'package:family_stories/features/elder/presentation/elder_record_view.dart';
import 'package:family_stories/features/recording/data/memory_draft_store.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/demo_story_repository.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

import '../test/helpers/elder.dart';
import 'helpers/demo.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Spec 08 AC-7, in demo mode: turn elder mode on for Sitto, tell a story,
  // keep it private, listen to the family, turn the mode off.
  //
  // Real here: the screens, the router, the settings on the phone and the
  // saver. Faked: the microphone and the player.
  testWidgets('elder mode: tell, keep private, listen, turn off', (
    tester,
  ) async {
    await restoringErrorHandlers(() async {
      final root = await (await getTemporaryDirectory()).createTemp('elder_');
      final drafts = MemoryDraftStore();
      final engine = ElderEngine();
      final stories = DemoStoryRepository();
      await stories.createStory(
        Story(
          id: '',
          spaceId: 'demo-space',
          title: 'The first Om Ali (sample)',
          visibility: StoryVisibility.family,
          audioPath: 'demo/om-ali.m4a',
          durationSeconds: 154,
          createdBy: 'mona-user',
          createdAt: DateTime(2026),
          narratorIds: const ['p-mama'],
        ),
      );
      await bootstrap(
        () => ProviderScope(
          overrides: [
            elderModeEnabledProvider.overrideWith((ref) async => true),
            homeV2EnabledProvider.overrideWith((ref) async => true),
            fastSendProvider.overrideWithValue(false),
            storyRepositoryProvider.overrideWithValue(stories),
            audioEngineProvider.overrideWithValue(engine),
            draftStoreProvider.overrideWithValue(drafts),
            recorderServiceProvider.overrideWithValue(
              ElderRecorder(drafts, directory: Directory(root.path)),
            ),
          ],
          child: Consumer(
            builder: (context, ref, _) =>
                AppShell(settings: ref.watch(settingsControllerProvider)),
          ),
        ),
      );
      // Not pumpAndSettle: the record button breathes for ever.
      Future<void> settle() async {
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await settle();
        await tester.tap(finder);
        await settle();
        await beat(tester);
      }

      await settle();
      for (final key in [
        'onboarding_next',
        'onboarding_skip',
        'consent_deny',
      ]) {
        final button = find.byKey(Key(key));
        if (button.evaluate().isEmpty) continue;
        await tester.tap(button);
        await settle();
      }

      await tap(find.bySemanticsLabel('Settings').first);
      await tap(find.byKey(const Key('settings_elder')));
      await tap(find.byKey(const Key('elder_person_p-sitto')));
      await tap(find.byKey(const Key('elder_confirm')));
      expect(find.byType(ElderHomeView), findsOneWidget);
      expect(find.text('1 new family story'), findsOneWidget);

      await tap(find.byKey(const Key('elder_tell')));
      await tap(find.byType(RecordButton));
      await beat(tester, 1500);
      await tap(find.byKey(const Key('elder_done')));
      expect(find.byType(ElderShareView), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('elder_keep')));
      await settle();
      await tester.tap(find.byKey(const Key('elder_keep')));
      for (var i = 0; i < 100; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        if (find.byType(ElderThanksView).evaluate().isNotEmpty) break;
      }
      expect(find.byType(ElderThanksView), findsOneWidget);
      await beat(tester);
      await tap(find.byKey(const Key('elder_thanks')));

      await tap(find.byKey(const Key('elder_listen')));
      await tap(find.byKey(const Key('elder_story_s-0')));
      expect(engine.log, contains('play'));
      await beat(tester, 1500);
      await tap(find.byKey(const Key('elder_back')));

      await tester.ensureVisible(find.byKey(const Key('elder_name')));
      await settle();
      final name = tester.getCenter(find.byKey(const Key('elder_name')));
      final press = await tester.startGesture(name);
      await tester.pump(const Duration(milliseconds: 2200));
      await press.up();
      await settle();
      await beat(tester);
      await tap(find.byKey(const Key('elder_turn_off')));
      expect(find.byType(ElderHomeView), findsNothing);
    });
  });
}
