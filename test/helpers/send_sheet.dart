import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/transfer_providers.dart';
import 'package:family_stories/core/media/transfer_queue.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/features/family/data/family_repository.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/recording/data/memory_draft_store.dart';
import 'package:family_stories/features/recording/presentation/send_story_sheet.dart';
import 'package:family_stories/features/safety/presentation/terms_sheet.dart';
import 'package:family_stories/features/settings/data/settings_repository.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/player/audio_engine.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockQueue extends Mock implements TransferQueue {}

class MockEngine extends Mock implements AudioEngine {}

class _Family extends Mock implements FamilyRepository {}

class _FakeDraft extends Fake implements StoryDraft {}

class _FakeStory extends Fake implements Story {}

/// The send sheet with a fake family, queue and player.
class SendSheetHarness {
  final queue = MockQueue();
  final engine = MockEngine();
  final drafts = MemoryDraftStore();

  /// The story handed to the queue.
  Story? sent;
  bool? result;

  /// True to have the rules asked before sending.
  bool? termsRequired;
  late SharedPreferences prefs;

  Future<void> setUp({String? lastNarrator = 'p1', String? topic}) async {
    registerFallbackValue(_FakeDraft());
    registerFallbackValue(_FakeStory());
    registerFallbackValue(Duration.zero);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    await drafts.save(
      StoryDraft(
        id: 'd1',
        filePath: '/tmp/take.m4a',
        durationSeconds: 125,
        updatedAt: DateTime(2026, 12, 24),
        createdAt: DateTime(2026, 12, 24),
        narratorPersonId: lastNarrator,
        topic: topic,
      ),
    );
    when(() => engine.completed).thenAnswer((_) => const Stream.empty());
    when(engine.stop).thenAnswer((_) async {});
    when(engine.pause).thenAnswer((_) async {});
    when(engine.play).thenAnswer((_) async {});
    when(() => engine.position).thenReturn(Duration.zero);
    when(
      () => engine.load(any(), position: any(named: 'position')),
    ).thenAnswer((_) async {});
    when(() => queue.send(any(), any())).thenAnswer((i) async {
      return sent = i.positionalArguments[1] as Story;
    });
  }

  List<Override> get overrides {
    final family = _Family();
    when(family.getMySpace).thenAnswer(
      (_) async => const Success(
        FamilySpace(id: 'sp1', name: 'Family', inviteCode: 'X'),
      ),
    );
    when(() => family.listPersons('sp1')).thenAnswer(
      (_) async => const Success(<Person>[
        Person(id: 'p1', spaceId: 'sp1', fullName: 'Sitto', createdBy: 'u1'),
      ]),
    );
    when(() => family.listMembers('sp1')).thenAnswer(
      (_) async => const Success(<FamilyMember>[
        FamilyMember(
          id: 'm1',
          userId: 'u1',
          displayName: 'Mona',
          role: 'owner',
        ),
        FamilyMember(
          id: 'm2',
          userId: 'u2',
          displayName: 'Omar',
          role: 'member',
        ),
      ]),
    );
    return [
      draftStoreProvider.overrideWithValue(drafts),
      familyRepositoryProvider.overrideWithValue(family),
      settingsRepositoryProvider.overrideWithValue(SettingsRepository(prefs)),
      transferQueueProvider.overrideWithValue(queue),
      previewEngineProvider.overrideWithValue(engine),
      currentUserIdProvider.overrideWithValue('u1'),
      termsRequiredProvider.overrideWithValue(termsRequired),
    ];
  }

  /// An app with a button that opens the sheet, the way the record screen
  /// does. The scope sits above the navigator, so the sheet sees it.
  Widget app({Locale locale = const Locale('en'), bool dark = false}) =>
      ProviderScope(
        overrides: overrides,
        child: AppUi.testWrap(
          ScreenUtilInit(
            designSize: AppDimens.designSize,
            builder: (context, _) => MaterialApp(
              debugShowCheckedModeBanner: false,
              locale: locale,
              theme: dark ? AppTheme.dark : AppTheme.light,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: TextButton(
                      onPressed: () async =>
                          result = await showSendStorySheet(context, 'd1'),
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
