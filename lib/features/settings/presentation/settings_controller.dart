import 'dart:async';

import 'package:family_stories/core/di/dependencies.dart';
import 'package:family_stories/core/media/download_plan.dart';
import 'package:family_stories/core/notifications/reminder_planner.dart';
import 'package:family_stories/features/settings/data/app_settings.dart';
import 'package:family_stories/features/settings/data/settings_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Override in tests: `settingsRepositoryProvider.overrideWithValue(fake)`.
final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => Dependencies.settingsRepository,
);

final settingsControllerProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

/// Holds the current [AppSettings]; changes are applied immediately and
/// persisted in the background.
class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.watch(settingsRepositoryProvider).load();

  void setLocale(Locale? locale) =>
      _update(state.copyWith(locale: () => locale));

  void setThemeMode(ThemeMode themeMode) =>
      _update(state.copyWith(themeMode: themeMode));

  void setLastNarrator(String? personId) =>
      _update(state.copyWith(lastNarratorId: () => personId));

  void setShowPrompts({required bool value}) =>
      _update(state.copyWith(showPrompts: value));

  void setStorageLimit(StorageLimit limit) =>
      _update(state.copyWith(storageLimit: limit));

  void setDownloadPolicy(DownloadPolicy policy) =>
      _update(state.copyWith(downloadPolicy: policy));

  void setElderMode(String personId, {String? setByName}) => _update(
    state.copyWith(
      elderPersonId: () => personId,
      elderSetByName: () => setByName,
    ),
  );

  void clearElderMode() => _update(
    state.copyWith(elderPersonId: () => null, elderSetByName: () => null),
  );

  void setRemindersOn({required bool value}) =>
      _update(state.copyWith(remindersOn: value));

  void setReminderKind(String slug, {required bool on}) => _update(
    state.copyWith(
      reminderKindsOff: on
          ? state.reminderKindsOff.difference({slug})
          : state.reminderKindsOff.union({slug}),
    ),
  );

  void setReminderTime(int minutes) =>
      _update(state.copyWith(reminderMinutes: allowedReminderMinutes(minutes)));

  void setReminderNames({required bool value}) =>
      _update(state.copyWith(reminderNames: value));

  void setPushStories({required bool value}) =>
      _update(state.copyWith(pushStories: value));

  void _update(AppSettings next) {
    if (next == state) return;
    state = next;
    unawaited(ref.read(settingsRepositoryProvider).save(next));
  }
}
