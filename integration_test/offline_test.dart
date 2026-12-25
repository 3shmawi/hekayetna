import 'dart:io';

import 'package:drift/native.dart';
import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/app_shell.dart';
import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/app/transfer_providers.dart';
import 'package:family_stories/bootstrap.dart';
import 'package:family_stories/core/di/dependencies.dart';
import 'package:family_stories/core/local_db/local_database.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/media/audio_cache.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/connectivity.dart';
import 'package:family_stories/core/network/connectivity_provider.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/demo_story_repository.dart';
import 'package:family_stories/features/stories/presentation/home/home_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

import '../test/helpers/audio_fakes.dart';
import '../test/helpers/sync_fakes.dart';
import '../test/helpers/wav_bytes.dart';
import 'helpers/demo.dart';

/// The server's audio is a real file on the phone, so the real player can
/// "stream" it without a network.
class _Server extends DemoStoryRepository {
  _Server(this.object);

  final File object;
  bool online = true;

  @override
  Future<Result<String>> createAudioUrl(String audioPath) async =>
      online ? Success(object.path) : const Failed(NetworkFailure());

  @override
  Future<Result<int?>> audioSize(String storagePath) async =>
      Success(object.lengthSync());
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Spec 14 AC-1, in demo mode: play a story, it is kept, it plays again with
  // no connection; keep it and see Settings › Storage.
  //
  // Real here: the screens, the library, the on-device database, the files and
  // the player. Faked: the server, the connection and the background
  // downloader, so this does not test a download or airplane mode on a device.
  testWidgets('play once, then listen with no internet', (tester) async {
    await restoringErrorHandlers(() async {
      final root = await (await getTemporaryDirectory()).createTemp('offline_');
      final object = File('${root.path}/server.wav')
        ..writeAsBytesSync(wavBytes(8000, sampleRate: 16000));
      final store = LocalStore(LocalDatabase(NativeDatabase.memory()));
      final cache = AudioCache(store: store, root: root);
      final downloader = FakeDownloader(
        (id) => cache.absolute(cache.relativePath(id, 'part')),
      );
      final repository = _Server(object);
      final server = FakeSyncRemote()
        ..put(RowKind.person, personRow('p1'))
        ..put(RowKind.story, {
          ...storyRow('s1', title: 'How we met', narrators: ['p1']),
          'audio_path': 'sp/u1/s1/a.wav',
          'created_by': 'someone-else',
        });
      await bootstrap(
        () => ProviderScope(
          overrides: [
            homeV2EnabledProvider.overrideWith((ref) async => true),
            localStoreProvider.overrideWithValue(store),
            syncRemoteProvider.overrideWithValue(server),
            remoteStoryRepositoryProvider.overrideWithValue(repository),
            audioSetupProvider.overrideWithValue(
              AudioSetup(cache: cache, downloader: downloader),
            ),
            connectionCheckProvider.overrideWithValue(
              () async => ConnectionKind.mobile,
            ),
            connectionKindProvider.overrideWith(
              (ref) => Stream.value(ConnectionKind.mobile),
            ),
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

      await tester.tap(find.bySemanticsLabel('Play story').first);
      await settle();
      expect(downloader.ids, ['s1']);
      downloader.complete('s1', content: object.readAsBytesSync());
      await settle();
      expect(find.byKey(const Key('on_phone_icon')), findsOneWidget);
      await beat(tester, 1500);

      repository.online = false;
      await tester.tap(find.byKey(const Key('card_more')).first);
      await settle();
      await tester.tap(find.text('Keep on this phone'));
      await settle();
      await beat(tester);

      await tester.tap(find.byKey(const Key('rail_on_phone')));
      await settle();
      expect(find.text('How we met'), findsWidgets);
      await beat(tester, 1500);

      await tester.tap(find.bySemanticsLabel('Settings').first);
      await settle();
      await tester.tap(find.byKey(const Key('settings_storage')));
      await settle();
      expect(find.byKey(const Key('storage_used')), findsOneWidget);
      await beat(tester, 1500);
    });
  });
}
