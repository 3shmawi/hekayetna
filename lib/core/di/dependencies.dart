import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/core/auth/backend_auth.dart';
import 'package:family_stories/core/backend/backend.dart';
import 'package:family_stories/core/config/app_flavor.dart';
import 'package:family_stories/core/feature_flags/feature_flags.dart';
import 'package:family_stories/core/local_db/local_database.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/core/review/review_prompt.dart';
import 'package:family_stories/features/onboarding/data/onboarding.dart';
import 'package:family_stories/features/recording/data/draft_recovery.dart';
import 'package:family_stories/features/recording/data/draft_store.dart';
import 'package:family_stories/features/recording/data/file_draft_store.dart';
import 'package:family_stories/features/settings/data/settings_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Composition root: long-lived objects created once at start-up.
/// Add new repositories / services here.
abstract final class Dependencies {
  static late final SettingsRepository settingsRepository;

  /// Private on-device store for unpublished recording drafts.
  static late final DraftStore draftStore;

  /// The on-device database (spec 12); null while `local_first` is off or no
  /// backend is configured.
  static LocalStore? localStore;

  /// Decided once per start, so a flag change can't swap the data source
  /// under a running app.
  static Future<bool> _localFirst() async {
    if (!Backend.isConfigured) return false;
    if (!AppFlavor.current.isProd) return true;
    return await FeatureFlags.isEnabled(
      Flags.localFirst,
    ).timeout(const Duration(seconds: 1), onTimeout: () => false);
  }

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    settingsRepository = SettingsRepository(prefs);
    await ReviewPrompt.recordLaunch(prefs);
    Onboarding.load(prefs);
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
    }
    await Auth.start(BackendAuthService());
  }
}
