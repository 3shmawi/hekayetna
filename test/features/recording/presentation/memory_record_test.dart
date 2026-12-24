import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/ui/record_button.dart';
import 'package:family_stories/features/family/data/family_repository.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/data/remembrance_flag.dart';
import 'package:family_stories/features/recording/data/memory_draft_store.dart';
import 'package:family_stories/features/recording/data/recorder_service.dart';
import 'package:family_stories/features/recording/presentation/record_page.dart';
import 'package:family_stories/features/settings/data/settings_repository.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/pump_app.dart';
import '../../../helpers/remembrance.dart';
import '../../../helpers/send_sheet.dart';

class _Recorder implements RecorderService {
  final _controller = StreamController<RecorderState>.broadcast();
  final started = <({String? narrator, String? topic, String? about})>[];
  final _state = const RecorderState(status: RecorderStatus.idle);

  @override
  RecorderState get state => _state;
  @override
  Stream<RecorderState> watch() => _controller.stream;
  @override
  Stream<double> get levels => const Stream.empty();
  @override
  List<int>? get waveform => null;
  @override
  Future<bool> ensurePermission() async => true;
  @override
  Future<void> continueDraft(String draftId) async {}
  @override
  Future<void> start({
    required String draftId,
    String? narratorPersonId,
    String? topic,
    String? promptId,
    String? aboutPersonId,
  }) async => started.add((
    narrator: narratorPersonId,
    topic: topic,
    about: aboutPersonId,
  ));
  @override
  Future<void> pause({PauseReason reason = PauseReason.user}) async {}
  @override
  Future<void> resume() async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> discard() async {}
  @override
  Future<void> dispose() async {}
}

class _Family extends Mock implements FamilyRepository {}

const _me = Person(id: 'me', spaceId: 'sp', fullName: 'Mona', createdBy: 'u1');

void main() {
  late _Recorder recorder;

  Future<void> pump(
    WidgetTester t, {
    String? about = 'giddu',
    String? myPerson = 'me',
    bool flag = true,
  }) async {
    SharedPreferences.setMockInitialValues({
      // The last narrator is the person who passed: never assumed here.
      'settings.last_narrator_id': 'giddu',
    });
    final prefs = await SharedPreferences.getInstance();
    recorder = _Recorder();
    final family = _Family();
    when(family.getMySpace).thenAnswer(
      (_) async =>
          const Success(FamilySpace(id: 'sp', name: 'F', inviteCode: 'X')),
    );
    when(
      () => family.listPersons('sp'),
    ).thenAnswer((_) async => Success([giddu, _me]));
    when(() => family.listMembers('sp')).thenAnswer(
      (_) async => Success([
        FamilyMember(
          id: 'm',
          userId: 'u1',
          displayName: 'Mona',
          role: 'owner',
          personId: myPerson,
        ),
      ]),
    );
    await t.pumpApp(
      ProviderScope(
        overrides: [
          draftStoreProvider.overrideWithValue(MemoryDraftStore()),
          recorderServiceProvider.overrideWithValue(recorder),
          familyRepositoryProvider.overrideWithValue(family),
          currentUserIdProvider.overrideWithValue('u1'),
          settingsRepositoryProvider.overrideWithValue(
            SettingsRepository(prefs),
          ),
          remembranceEnabledProvider.overrideWith((ref) async => flag),
        ],
        child: RecordPage(about: about),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> record(WidgetTester t) async {
    await t.tap(find.byType(RecordButton));
    await t.pumpAndSettle();
  }

  testWidgets('a memory: me speaking, him in the story, the topic', (t) async {
    await pump(t);

    expect(find.text('A memory of Giddu Mahmoud'), findsOneWidget);
    expect(find.textContaining('Mona'), findsWidgets);
    await t.expectAccessible();
    await record(t);

    expect(recorder.started.single, (
      narrator: 'me',
      topic: 'life_events',
      about: 'giddu',
    ));
  });

  testWidgets('not linked to a person: no narrator is chosen', (t) async {
    await pump(t, myPerson: null);
    await record(t);

    expect(recorder.started.single.narrator, isNull);
    expect(recorder.started.single.about, 'giddu');
  });

  testWidgets('it can be removed before recording', (t) async {
    await pump(t);
    await t.tap(find.byKey(const Key('record_memory')));
    await t.pumpAndSettle();
    await record(t);

    expect(find.byKey(const Key('record_memory')), findsNothing);
    expect(recorder.started.single.about, isNull);
    expect(recorder.started.single.narrator, 'giddu');
  });

  testWidgets('flag off or a hostile value changes nothing', (t) async {
    for (final (about, flag) in [
      ('giddu', false),
      ('me', true), // alive
      ('nobody', true),
      ("giddu'; drop table persons; --", true),
      ('a' * 5000, true),
      ('', true),
    ]) {
      await pump(t, about: about, flag: flag);
      await record(t);

      expect(find.byKey(const Key('record_memory')), findsNothing);
      expect(recorder.started.single, (
        narrator: 'giddu',
        topic: null,
        about: null,
      ), reason: about);
      await t.pumpWidget(const SizedBox());
    }
  });

  group('the send sheet (fast send)', () {
    testWidgets('puts him in the story and assumes no narrator', (t) async {
      final h = SendSheetHarness();
      await h.setUp(lastNarrator: null);
      await h.drafts.save(
        StoryDraft(
          id: 'd1',
          filePath: '/tmp/take.m4a',
          durationSeconds: 125,
          updatedAt: DateTime(2026, 12, 24),
          aboutPersonId: 'p1',
        ),
      );
      await h.prefs.setString('settings.last_narrator_id', 'p1');
      t.view
        ..physicalSize = const Size(1125, 2436)
        ..devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(h.app());
      await t.tap(find.text('open'));
      await t.pumpAndSettle();

      await t.tap(find.byKey(const Key('send_button')));
      await t.pumpAndSettle();

      expect(h.sent!.peopleIds, ['p1']);
      expect(h.sent!.narratorIds, isEmpty);
    });
  });
}
