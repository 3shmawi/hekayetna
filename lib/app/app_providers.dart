import 'dart:ui';

import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/app/transfer_providers.dart';
import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/core/backend/backend.dart';
import 'package:family_stories/core/device/screen_awake.dart';
import 'package:family_stories/core/di/dependencies.dart';
import 'package:family_stories/features/family/data/demo_family_repository.dart';
import 'package:family_stories/features/family/data/family_repository.dart';
import 'package:family_stories/features/family/data/local_family_repository.dart';
import 'package:family_stories/features/family/data/supabase_family_repository.dart';
import 'package:family_stories/features/photos/data/demo_photo_repository.dart';
import 'package:family_stories/features/photos/data/local_photo_repository.dart';
import 'package:family_stories/features/photos/data/photo_repository.dart';
import 'package:family_stories/features/photos/data/supabase_photo_repository.dart';
import 'package:family_stories/features/recording/data/audio_file_importer.dart';
import 'package:family_stories/features/recording/data/audio_file_picker.dart';
import 'package:family_stories/features/recording/data/draft_store.dart';
import 'package:family_stories/features/recording/data/recorder_service.dart';
import 'package:family_stories/features/recording/data/recording_background.dart';
import 'package:family_stories/features/recording/data/recording_background_binder.dart';
import 'package:family_stories/features/recording/data/segment_recorder.dart';
import 'package:family_stories/features/recording/data/segmented_recorder_service.dart';
import 'package:family_stories/features/recording/data/storage_space.dart';
import 'package:family_stories/features/safety/data/demo_safety_repository.dart';
import 'package:family_stories/features/safety/data/safety_repository.dart';
import 'package:family_stories/features/safety/data/supabase_safety_repository.dart';
import 'package:family_stories/features/safety/data/terms.dart';
import 'package:family_stories/features/stories/data/demo_story_repository.dart';
import 'package:family_stories/features/stories/data/local_story_repository.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:family_stories/features/stories/data/supabase_story_repository.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Feature providers: every screen reads its data through one of these.
/// With no Supabase project configured ([Backend.isConfigured] false) the
/// app runs on in-memory demo repositories and the UI says so on screen.
final isDemoModeProvider = Provider<bool>((ref) => !Backend.isConfigured);

/// The signed-in user's id; the demo user when no backend is configured.
/// Follows sign-in and sign-out, so nothing keeps the last member's data.
final currentUserIdProvider = Provider<String?>((ref) {
  if (ref.watch(isDemoModeProvider)) return 'demo-user';
  final id = Backend.client.auth.currentUser?.id;
  void changed() {
    if (Auth.user.value?.id != id) ref.invalidateSelf();
  }

  Auth.user.addListener(changed);
  ref.onDispose(() => Auth.user.removeListener(changed));
  return id;
});

final supabaseClientProvider = Provider<SupabaseClient>(
  (ref) => Backend.client,
);

/// Direct backend access, for what must ask the server (sync, saving).
final remoteFamilyRepositoryProvider = Provider<FamilyRepository>((ref) {
  if (ref.watch(isDemoModeProvider)) return DemoFamilyRepository();
  return SupabaseFamilyRepository(ref.watch(supabaseClientProvider));
});

final remotePhotoRepositoryProvider = Provider<PhotoRepository>((ref) {
  if (ref.watch(isDemoModeProvider)) return DemoPhotoRepository();
  return SupabasePhotoRepository(ref.watch(supabaseClientProvider));
});

final remoteStoryRepositoryProvider = Provider<StoryRepository>((ref) {
  if (ref.watch(isDemoModeProvider)) return DemoStoryRepository();
  return SupabaseStoryRepository(ref.watch(supabaseClientProvider));
});

/// What screens use: the on-device database when `local_first` is on.
final familyRepositoryProvider = Provider<FamilyRepository>((ref) {
  final remote = ref.watch(remoteFamilyRepositoryProvider);
  final engine = ref.watch(syncEngineProvider);
  final userId = ref.watch(currentUserIdProvider);
  if (engine == null || userId == null) return remote;
  return LocalFamilyRepository(engine: engine, remote: remote, userId: userId);
});

final photoRepositoryProvider = Provider<PhotoRepository>((ref) {
  final remote = ref.watch(remotePhotoRepositoryProvider);
  final engine = ref.watch(syncEngineProvider);
  if (engine == null) return remote;
  return LocalPhotoRepository(engine: engine, remote: remote);
});

final storyRepositoryProvider = Provider<StoryRepository>((ref) {
  final remote = ref.watch(remoteStoryRepositoryProvider);
  final engine = ref.watch(syncEngineProvider);
  if (engine == null) return remote;
  return LocalStoryRepository(
    engine: engine,
    remote: remote,
    queue: ref.watch(transferQueueProvider),
  );
});

/// Reporting and hiding (spec 19).
final safetyRepositoryProvider = Provider<SafetyRepository>((ref) {
  if (ref.watch(isDemoModeProvider)) return DemoSafetyRepository();
  return SupabaseSafetyRepository(ref.watch(supabaseClientProvider));
});

/// Who accepted the rules, on this phone and on the server.
final termsStoreProvider = Provider<TermsStore>(
  (ref) => TermsStore(
    remote: ref.watch(isDemoModeProvider)
        ? null
        : SupabaseTermsRemote(ref.watch(supabaseClientProvider)),
  ),
);

final recorderServiceProvider = Provider<RecorderService>((ref) {
  final service = SegmentedRecorderService(
    draftStore: ref.watch(draftStoreProvider),
    recorder: RecordSegmentRecorder(),
    freeBytes: StorageSpace.freeBytes,
    screenAwake: const WakelockScreenAwake(),
  );
  ref.onDispose(service.dispose);
  // Rotation needs the foreground (iOS cannot restart capture from the
  // background); see SegmentedRecorderService.setForeground.
  final lifecycle = AppLifecycleListener(
    onStateChange: (s) => service.setForeground(s == AppLifecycleState.resumed),
  );
  ref.onDispose(lifecycle.dispose);
  final binder = RecordingBackgroundBinder(
    recorder: service,
    background: createRecordingBackground(),
    labels: _recordingLabels,
  );
  ref.onDispose(binder.dispose);
  return service;
});

/// Notification text in the phone's language (the service has no
/// BuildContext).
BackgroundLabels _recordingLabels() {
  final l10n = lookupAppLocalizations(PlatformDispatcher.instance.locale);
  return BackgroundLabels(
    title: l10n.recordNotificationTitle,
    pausedTitle: l10n.recordNotificationPausedTitle,
    pause: l10n.recordNotificationPause,
    resume: l10n.recordNotificationResume,
    stop: l10n.recordNotificationStop,
  );
}

/// Private on-device draft recordings. Created in [Dependencies.init].
final draftStoreProvider = Provider<DraftStore>(
  (ref) => Dependencies.draftStore,
);

/// The system picker for choosing a recording already on the phone.
final audioFilePickerProvider = Provider<AudioFilePicker>(
  (ref) => const SystemAudioFilePicker(),
);

/// Turns a picked recording into a draft for the save screen.
final audioFileImporterProvider = Provider<AudioFileImporter>(
  (ref) => AudioFileImporter(drafts: ref.watch(draftStoreProvider)),
);
