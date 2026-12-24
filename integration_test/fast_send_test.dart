import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/app_shell.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/app/transfer_providers.dart';
import 'package:family_stories/bootstrap.dart';
import 'package:family_stories/core/di/dependencies.dart';
import 'package:family_stories/core/local_db/local_database.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/media/audio_cache.dart';
import 'package:family_stories/core/media/transfer_uploader.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/recording/data/memory_draft_store.dart';
import 'package:family_stories/features/recording/data/recorder_service.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/presentation/home/home_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

import '../test/helpers/sync_fakes.dart';
import '../test/helpers/transfer_fakes.dart';
import '../test/helpers/wav_bytes.dart';
import 'helpers/demo.dart';

/// The fake server: what the queue saves is what the next sync reads.
class _Server extends FakeRemote {
  _Server(super.faults, this.server);

  final FakeSyncRemote server;

  @override
  Future<Result<Story>> saveStory(Story story) {
    server.put(RowKind.story, story.toRow());
    return super.saveStory(story);
  }
}

/// A take of ten seconds that needs no microphone (and no permission
/// prompt in CI).
class _Recorder implements RecorderService {
  _Recorder(this.drafts, this.directory);

  final MemoryDraftStore drafts;
  final Directory directory;
  final _states = StreamController<RecorderState>.broadcast();
  var _state = const RecorderState(status: RecorderStatus.idle);

  void _emit(RecorderState state) => _states.add(_state = state);

  @override
  RecorderState get state => _state;
  @override
  Stream<RecorderState> watch() => _states.stream;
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
  }) async {
    final file = File('${directory.path}/$draftId.wav')
      ..writeAsBytesSync(wavBytes(10000, sampleRate: 16000));
    await drafts.save(
      StoryDraft(
        id: draftId,
        filePath: file.path,
        durationSeconds: 10,
        updatedAt: DateTime.now(),
      ),
    );
    _emit(
      RecorderState(
        status: RecorderStatus.recording,
        draftId: draftId,
        elapsed: const Duration(seconds: 10),
      ),
    );
  }

  @override
  Future<void> pause({PauseReason reason = PauseReason.user}) async {}
  @override
  Future<void> resume() async {}
  @override
  Future<void> stop() async => _emit(
    RecorderState(status: RecorderStatus.idle, draftId: _state.draftId),
  );
  @override
  Future<void> discard() async {}
  @override
  Future<void> dispose() async {}
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Spec 13 AC-10, in demo mode: record, Done, title, Send, the card says
  // it is sending and then sent, play it.
  //
  // Real here: the screens, the send queue, the on-device database, the
  // platform's AAC encoder and player. Faked: the microphone, the server and
  // the background uploader, so this does not test an upload.
  testWidgets('record, send in one tap, watch it go, play it', (tester) async {
    await restoringErrorHandlers(() async {
      final root = await (await getTemporaryDirectory()).createTemp('send_');
      final store = LocalStore(LocalDatabase(NativeDatabase.memory()));
      final drafts = MemoryDraftStore();
      final faults = Faults();
      final server = FakeSyncRemote()..put(RowKind.person, personRow('p1'));
      final remote = _Server(faults, server);
      // The upload is moved along by hand so every state can be seen.
      final uploader = FakeUploader(faults, remote)..auto = null;
      await bootstrap(
        () => ProviderScope(
          overrides: [
            homeV2EnabledProvider.overrideWith((ref) async => true),
            localStoreProvider.overrideWithValue(store),
            syncRemoteProvider.overrideWithValue(server),
            transferSetupProvider.overrideWithValue(
              TransferSetup(
                cache: AudioCache(store: store, root: root),
                uploader: uploader,
                fastSend: true,
              ),
            ),
            transferRemoteProvider.overrideWithValue(remote),
            draftStoreProvider.overrideWithValue(drafts),
            recorderServiceProvider.overrideWithValue(_Recorder(drafts, root)),
          ],
          child: Consumer(
            builder: (context, ref, _) =>
                AppShell(settings: ref.watch(settingsControllerProvider)),
          ),
        ),
      );
      // Not pumpAndSettle: the tab bar's record button breathes for ever.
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
      await beat(tester, 1500);

      await tester.tap(find.bySemanticsLabel('Record a story').first);
      await settle();
      await tester.tap(find.byType(RecordButton));
      await tester.pump(const Duration(seconds: 1));
      await beat(tester);
      await tester.tap(find.text('Done'));
      await settle();
      expect(find.text('Send your story'), findsOneWidget);
      await beat(tester);

      await tester.enterText(find.byKey(const Key('send_title')), 'How we met');
      await beat(tester);
      await tester.tap(find.byKey(const Key('send_button')));

      Future<void> until(bool Function() done) async {
        for (var i = 0; i < 100 && !done(); i++) {
          await tester.pump(const Duration(milliseconds: 100));
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        expect(done(), isTrue);
      }

      await until(() => find.text('How we met').evaluate().isNotEmpty);
      await until(() => uploader.running.isNotEmpty);
      uploader.progress(uploader.running.keys.single, 0.4);
      await until(() => find.text('Sending · 40%').evaluate().isNotEmpty);
      await beat(tester, 1500);

      uploader.end(uploader.running.keys.single, UploadOutcome.complete);
      await until(() => find.text('Sent').evaluate().isNotEmpty);
      await beat(tester, 1500);
      expect(remote.creates, 1);

      await tester.tap(find.bySemanticsLabel('Play story').first);
      await tester.pump(const Duration(milliseconds: 800));
      await beat(tester, 1500);
    });
  });
}
