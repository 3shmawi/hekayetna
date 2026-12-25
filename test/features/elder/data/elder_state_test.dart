import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/elder/data/elder_heard_store.dart';
import 'package:family_stories/features/elder/data/elder_mode.dart';
import 'package:family_stories/features/elder/domain/elder_logic.dart';
import 'package:family_stories/features/elder/presentation/elder_providers.dart';
import 'package:family_stories/features/family/data/family_repository.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/settings/data/settings_repository.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/listening_store.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/domain/story_form_validation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/sync_fakes.dart';

class _Family extends Mock implements FamilyRepository {}

const _space = FamilySpace(id: 'sp', name: 'F', inviteCode: 'X');
const _sitto = Person(
  id: 'sitto',
  spaceId: 'sp',
  fullName: 'Fatma',
  createdBy: 'u',
);

Story _story(
  String id, {
  String by = 'other',
  List<String> voices = const [],
}) => Story(
  id: id,
  spaceId: 'sp',
  title: id,
  visibility: StoryVisibility.family,
  audioPath: 'a',
  durationSeconds: 1,
  createdBy: by,
  createdAt: DateTime(2026),
  narratorIds: voices,
);

void main() {
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  ProviderContainer container([List<Override> more = const []]) {
    final c = ProviderContainer(
      overrides: [
        settingsRepositoryProvider.overrideWithValue(SettingsRepository(prefs)),
        ...more,
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('the person and who set it up are kept on the device only', () async {
    // Arrange
    final c = container();
    // Act
    c
        .read(settingsControllerProvider.notifier)
        .setElderMode('sitto', setByName: 'Omar');
    await pumpEventQueue();
    // Assert
    expect(prefs.getString('elder_mode_person_id'), 'sitto');
    expect(prefs.getString('elder_mode_set_by_name'), 'Omar');
    expect(SettingsRepository(prefs).load().elderPersonId, 'sitto');

    c.read(settingsControllerProvider.notifier).clearElderMode();
    await pumpEventQueue();
    expect(prefs.containsKey('elder_mode_person_id'), isFalse);
    expect(prefs.containsKey('elder_mode_set_by_name'), isFalse);
  });

  test('active needs the flag and a person', () async {
    for (final (flag, person, active) in [
      (true, 'sitto', true),
      (false, 'sitto', false),
      (true, null, false),
    ]) {
      final c = container([
        elderModeEnabledProvider.overrideWith((ref) async => flag),
      ]);
      final controller = c.read(settingsControllerProvider.notifier);
      person == null
          ? controller.clearElderMode()
          : controller.setElderMode(person);
      await c.read(elderModeEnabledProvider.future);
      expect(c.read(elderActiveProvider), active, reason: '$flag $person');
    }
  });

  group('person gone', () {
    late _Family family;

    setUp(() => family = _Family());

    Future<bool> gone({LocalStore? store}) async {
      await prefs.setString('elder_mode_person_id', 'sitto');
      final c = container([
        familyRepositoryProvider.overrideWithValue(family),
        localStoreProvider.overrideWithValue(store),
        syncEngineProvider.overrideWithValue(null),
      ]);
      final sub = c.listen(elderPersonGoneProvider, (_, _) {});
      addTearDown(sub.close);
      return await c.read(elderPersonGoneProvider.future);
    }

    void space(FamilySpace? value) =>
        when(family.getMySpace).thenAnswer((_) async => Success(value));
    void persons(List<Person> value) => when(
      () => family.listPersons('sp'),
    ).thenAnswer((_) async => Success(value));

    test('still in the family', () async {
      space(_space);
      persons([_sitto]);
      expect(await gone(), isFalse);
    });

    test('removed from the family', () async {
      space(_space);
      persons([
        const Person(id: 'x', spaceId: 'sp', fullName: 'X', createdBy: 'u'),
      ]);
      expect(await gone(), isTrue);
    });

    test('no family any more', () async {
      space(null);
      expect(await gone(), isTrue);
    });

    test('a phone that has not synced yet keeps the mode', () async {
      space(null);
      final store = memoryStore();
      addTearDown(store.close);
      expect(await gone(store: store), isFalse);
    });
  });

  test('heard stories: the listening table and the phone list', () async {
    final store = memoryStore();
    addTearDown(store.close);
    final listening = ListeningStore(store.database);
    await listening.save('half', const Duration(seconds: 9));
    await listening.finish('done');
    await listening.save('done', const Duration(seconds: 3));
    await ElderHeardStore(prefs).add('local');

    expect(await listening.finished(), {'done'});
    expect(ElderHeardStore(prefs).read(), {'local'});
    await ElderHeardStore(prefs).clear();
    expect(ElderHeardStore(prefs).read(), isEmpty);
  });

  test("new: someone else's story that was not heard", () {
    bool isNew(Story s, [Set<String> heard = const {}]) =>
        isNewForElder(s, heard: heard, userId: 'me', elderPersonId: 'sitto');
    expect(isNew(_story('a')), isTrue);
    expect(isNew(_story('a'), {'a'}), isFalse);
    expect(isNew(_story('a', by: 'me')), isFalse);
    expect(isNew(_story('a', voices: const ['sitto'])), isFalse);
  });

  test('title: the question, else the date, never too long', () {
    expect(elderTitle('  Why?  ', 'A story'), 'Why?');
    expect(elderTitle(null, 'A story from today'), 'A story from today');
    expect(elderTitle('   ', 'x'), 'x');
    for (final hostile in ['ق' * 500, '👵' * 500, "'; drop table x; --" * 40]) {
      expect(
        elderTitle(hostile, 'x').runes.length,
        lessThanOrEqualTo(StoryFormLimits.titleMax),
      );
    }
  });
}
