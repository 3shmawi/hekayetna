import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/app_shell.dart';
import 'package:family_stories/bootstrap.dart';
import 'package:family_stories/features/family/data/demo_family_repository.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/data/remembrance_flag.dart';
import 'package:family_stories/features/family/presentation/family_tree_providers.dart';
import 'package:family_stories/features/family/presentation/remembrance/remembrance_view.dart';
import 'package:family_stories/features/recording/presentation/record_page.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/demo_story_repository.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'helpers/demo.dart';

/// The demo family, with Giddu's date of passing set to today five years ago
/// (so the anniversary card shows whenever this runs) and one story in his
/// voice.
Future<(DemoFamilyRepository, DemoStoryRepository)> _family() async {
  final family = DemoFamilyRepository();
  final now = DateTime.now();
  await family.updatePerson(
    Person(
      id: 'p-giddu',
      spaceId: 'demo-space',
      fullName: 'Giddu Mahmoud (sample)',
      createdBy: 'demo-user',
      gender: PersonGender.male,
      approxDeathDate: '${now.year - 5}',
      deathDate: DateTime.utc(now.year - 5, now.month, now.day),
    ),
  );
  final stories = DemoStoryRepository();
  await stories.createStory(
    Story(
      id: '',
      spaceId: 'demo-space',
      title: 'The house in Shubra (sample)',
      visibility: StoryVisibility.family,
      audioPath: 'demo/shubra.m4a',
      durationSeconds: 95,
      createdBy: 'demo-user',
      createdAt: DateTime(2020),
      narratorIds: const ['p-giddu'],
    ),
  );
  return (family, stories);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Spec 09 AC-8, in demo mode: open Giddu from the tree, see his page, play
  // his voice, add a memory.
  testWidgets('remember Giddu: his page, his voice, a memory', (tester) async {
    await restoringErrorHandlers(() async {
      final (family, stories) = await _family();
      await bootstrap(
        () => ProviderScope(
          overrides: [
            remembranceEnabledProvider.overrideWith((ref) async => true),
            familyTreeGraphEnabledProvider.overrideWith((ref) async => true),
            familyRepositoryProvider.overrideWithValue(family),
            storyRepositoryProvider.overrideWithValue(stories),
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
      await tester.tap(find.text('Family').last);
      await settle();
      await beat(tester);

      await tester.tap(find.textContaining('Giddu Mahmoud').first);
      await settle();
      await beat(tester);
      await tester.tap(find.byKey(const Key('person_see_page')));
      await settle();
      expect(find.byType(RemembranceView), findsOneWidget);
      expect(find.textContaining('5 years ago'), findsOneWidget);
      await beat(tester, 1500);

      await tester.ensureVisible(find.text('Play his voice'));
      await settle();
      await tester.tap(find.text('Play his voice'));
      await settle();
      await beat(tester, 1500);

      await tester.ensureVisible(find.text('Add a memory'));
      await settle();
      await tester.tap(find.text('Add a memory'));
      await settle();
      expect(find.byType(RecordPage), findsOneWidget);
      expect(find.text('A memory of Giddu Mahmoud (sample)'), findsOneWidget);
      await beat(tester, 1500);
    });
  });
}
