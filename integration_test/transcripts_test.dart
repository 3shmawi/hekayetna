import 'package:family_stories/app/app_shell.dart';
import 'package:family_stories/bootstrap.dart';
import 'package:family_stories/features/memories/data/memories_flag.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_providers.dart';
import 'package:family_stories/features/transcripts/data/demo_transcript_repository.dart';
import 'package:family_stories/features/transcripts/data/transcripts_flag.dart';
import 'package:family_stories/features/transcripts/presentation/transcript_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/helpers/elder.dart' show ElderEngine;
import 'helpers/demo.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Spec 10, in demo mode (made-up words, nothing sent anywhere): find a
  // story by what was said, open its words and jump to a line. The sample
  // story has no audio file, so the player is a silent stand-in.
  testWidgets('search the words, then read along', (tester) async {
    await restoringErrorHandlers(() async {
      await bootstrap(
        () => ProviderScope(
          overrides: [
            homeV2EnabledProvider.overrideWith((ref) async => true),
            transcriptsEnabledProvider.overrideWith((ref) async => true),
            memoriesEnabledProvider.overrideWith((ref) async => false),
            audioEngineProvider.overrideWithValue(ElderEngine()),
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
        await tester.tap(finder);
        await settle();
      }

      await settle();
      for (final key in [
        'onboarding_next',
        'onboarding_skip',
        'consent_deny',
      ]) {
        final button = find.byKey(Key(key));
        if (button.evaluate().isNotEmpty) await tap(button);
      }

      await tap(find.byKey(const Key('home_search_field')));
      await tester.enterText(find.byKey(const Key('search_field')), 'Shubra');
      await settle();
      await beat(tester, 1500);

      await tap(find.byKey(const Key('search_words_s-om-ali')));
      await beat(tester, 1500);
      await tester.ensureVisible(find.byKey(const Key('story_words')));
      await settle();
      await tap(find.byKey(const Key('story_words')));
      expect(find.byType(TranscriptPage), findsOneWidget);
      await beat(tester, 1500);

      await tap(find.text(DemoTranscriptRepository.sampleSegments[2].text));
      final player = ProviderScope.containerOf(
        tester.element(find.byType(TranscriptPage)),
      ).read(audioPlayerControllerProvider);
      expect(player.position, const Duration(seconds: 21));
      await beat(tester, 2000);
      expect(tester.takeException(), isNull);
    });
  });
}
