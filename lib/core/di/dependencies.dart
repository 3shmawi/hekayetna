import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/core/auth/backend_auth.dart';
import 'package:family_stories/core/backend/backend.dart';
import 'package:family_stories/core/config/app_flavor.dart';
import 'package:family_stories/core/feature_flags/feature_flags.dart';
import 'package:family_stories/core/local_db/local_database.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/media/audio_cache.dart';
import 'package:family_stories/core/media/audio_downloader.dart';
import 'package:family_stories/core/media/transfer_store.dart';
import 'package:family_stories/core/media/transfer_uploader.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/core/review/review_prompt.dart';
import 'package:family_stories/features/elder/data/elder_mode.dart';
import 'package:family_stories/features/family/data/join_links_flag.dart';
import 'package:family_stories/features/family/data/pending_join.dart';
import 'package:family_stories/features/onboarding/data/onboarding.dart';
import 'package:family_stories/features/recording/data/draft_recovery.dart';
import 'package:family_stories/features/recording/data/draft_store.dart';
import 'package:family_stories/features/recording/data/file_draft_store.dart';
import 'package:family_stories/features/settings/data/settings_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The long-lived parts of sending in the background.
class TransferSetup {
  const TransferSetup({
    required this.cache,
    required this.uploader,
    required this.fastSend,
  });

  final AudioCache cache;
  final Uploader uploader;

  /// Whether new stories are sent this way.
  final bool fastSend;
}

/// What keeping stories on the phone needs (spec 14).
class AudioSetup {
  const AudioSetup({required this.cache, required this.downloader});

  final AudioCache cache;
  final Downloader downloader;
}

/// Composition root: long-lived objects created once at start-up.
/// Add new repositories / services here.
abstract final class Dependencies {
  static late final SettingsRepository settingsRepository;

  /// Private on-device store for unpublished recording drafts.
  static late final DraftStore draftStore;

  /// The on-device database (spec 12); null while `local_first` is off or no
  /// backend is configured.
  static LocalStore? localStore;

  /// What sending in the background needs (spec 13); null without the local
  /// database, and when `fast_send` is off with nothing left to send.
  static TransferSetup? transfers;

  /// Keeping stories on the phone; null while `audio_cache` is off or there
  /// is no local database.
  static AudioSetup? audio;

  /// Decided once per start, so a flag change can't swap the data source
  /// under a running app.
  static Future<bool> _localFirst() async {
    if (!Backend.isConfigured) return false;
    if (!AppFlavor.current.isProd) return true;
    return await FeatureFlags.isEnabled(
      Flags.localFirst,
      defaultValue: true,
    ).timeout(const Duration(seconds: 1), onTimeout: () => true);
  }

  static Future<bool> _fastSend() async {
    if (!AppFlavor.current.isProd) return true;
    return await FeatureFlags.isEnabled(
      Flags.fastSend,
    ).timeout(const Duration(seconds: 1), onTimeout: () => false);
  }

  static Future<bool> _audioCache() async {
    if (!AppFlavor.current.isProd) return true;
    return await FeatureFlags.isEnabled(
      Flags.audioCache,
      defaultValue: true,
    ).timeout(const Duration(seconds: 1), onTimeout: () => true);
  }

  static Future<bool> _elderMode() async {
    if (!AppFlavor.current.isProd) return true;
    return await FeatureFlags.isEnabled(
      Flags.elderMode,
    ).timeout(const Duration(seconds: 1), onTimeout: () => false);
  }

  static Future<void> _initMedia(LocalStore store) async {
    try {
      // Created even with the flags off: signing out must delete the files.
      // Only one instance, it listens for stories leaving the phone.
      final cache = AudioCache(
        store: store,
        root: await getApplicationSupportDirectory(),
      );
      await _initTransfers(store, cache);
      await _initAudio(cache);
    } on Object catch (error, stackTrace) {
      // The app then saves and plays stories the way it always did.
      await Monitoring.captureException(error, stackTrace);
    }
  }

  static Future<void> _initTransfers(LocalStore store, AudioCache cache) async {
    try {
      final fastSend = await _fastSend();
      // Turning the flag off never strands a story that is being sent.
      if (!fastSend && (await TransferStore(store).all()).isEmpty) return;
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await cache.excludeFromBackup();
      }
      final uploader = BackgroundUploader(apiKey: Backend.publishableKey)
        ..register();
      store.addStoryRemovalListener((ids) async {
        if (ids == null) return await uploader.cancelAll();
        for (final id in ids) {
          await uploader.cancel(id);
        }
      });
      transfers = TransferSetup(
        cache: cache,
        uploader: uploader,
        fastSend: fastSend,
      );
    } on Object catch (error, stackTrace) {
      // The app then saves stories the way it always did.
      await Monitoring.captureException(error, stackTrace);
    }
  }

  static Future<void> _initAudio(AudioCache cache) async {
    if (!await _audioCache()) return;
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await cache.excludeFromBackup();
    }
    audio = AudioSetup(
      cache: cache,
      downloader: BackgroundDownloaderDownloader(
        destination: (id) => cache.absolute(cache.relativePath(id, 'part')),
      )..register(),
    );
  }

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    settingsRepository = SettingsRepository(prefs);
    await ReviewPrompt.recordLaunch(prefs);
    Onboarding.load(prefs);
    // Set before the first frame, so an elder's phone never flashes the
    // normal app.
    ElderMode.active.value =
        settingsRepository.load().elderPersonId != null && await _elderMode();
    final docs = await getApplicationDocumentsDirectory();
    draftStore = FileDraftStore(directoryPath: '${docs.path}/drafts');
    // Spec 02: a take cut off by a kill becomes `interrupted`, never lost.
    await DraftRecovery(draftStore).runSafely();
    if (await _localFirst()) {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        try {
          await LocalDatabase.excludeFromBackup();
        } on Object catch (error, stackTrace) {
          await Monitoring.captureException(error, stackTrace);
        }
      }
      localStore = LocalStore(LocalDatabase.onDevice());
      await _initMedia(localStore!);
    }
    PendingJoin.load(
      prefs,
      // On unless the remote flag says otherwise, also when it is slow to
      // answer: a bad network must not take pasting away.
      enabled: await joinLinksFlag().timeout(
        const Duration(seconds: 1),
        onTimeout: () => true,
      ),
    );
    await Auth.start(BackendAuthService());
  }
}
