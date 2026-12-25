import 'package:family_stories/core/media/download_plan.dart';
import 'package:family_stories/core/notifications/reminder_planner.dart';
import 'package:family_stories/features/settings/data/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists [AppSettings] on the device.
class SettingsRepository {
  SettingsRepository(this._prefs);

  final SharedPreferences _prefs;

  static const _localeKey = 'settings.locale';
  static const _themeModeKey = 'settings.theme_mode';
  static const _narratorKey = 'settings.last_narrator_id';
  static const _promptsKey = 'settings.show_prompts';
  static const _limitKey = 'settings.storage_limit';
  static const _downloadKey = 'settings.download_policy';
  static const _remindersKey = 'settings.reminders_on';
  static const _kindsOffKey = 'settings.reminder_kinds_off';
  static const _timeKey = 'settings.reminder_minutes';
  static const _namesKey = 'settings.reminder_names';
  static const _pushKey = 'settings.push_stories';
  static const elderPersonKey = 'elder_mode_person_id';
  static const elderSetByKey = 'elder_mode_set_by_name';

  AppSettings load() {
    final languageCode = _prefs.getString(_localeKey);
    final themeModeName = _prefs.getString(_themeModeKey);
    return AppSettings(
      locale: languageCode == null ? null : Locale(languageCode),
      themeMode:
          ThemeMode.values.asNameMap()[themeModeName] ?? ThemeMode.system,
      lastNarratorId: _prefs.getString(_narratorKey),
      showPrompts: _prefs.getBool(_promptsKey) ?? true,
      storageLimit:
          StorageLimit.values.asNameMap()[_prefs.getString(_limitKey)] ??
          StorageLimit.gb1,
      downloadPolicy:
          DownloadPolicy.values.asNameMap()[_prefs.getString(_downloadKey)] ??
          DownloadPolicy.wifi,
      elderPersonId: _prefs.getString(elderPersonKey),
      elderSetByName: _prefs.getString(elderSetByKey),
      remindersOn: _prefs.getBool(_remindersKey) ?? true,
      reminderKindsOff: {...?_prefs.getStringList(_kindsOffKey)},
      reminderMinutes: allowedReminderMinutes(
        _prefs.getInt(_timeKey) ?? kDefaultReminderMinutes,
      ),
      reminderNames: _prefs.getBool(_namesKey) ?? false,
      pushStories: _prefs.getBool(_pushKey) ?? true,
    );
  }

  Future<void> _setOrRemove(String key, String? value) async {
    if (value == null) {
      await _prefs.remove(key);
    } else {
      await _prefs.setString(key, value);
    }
  }

  Future<void> save(AppSettings settings) async {
    final locale = settings.locale;
    if (locale == null) {
      await _prefs.remove(_localeKey);
    } else {
      await _prefs.setString(_localeKey, locale.languageCode);
    }
    await _prefs.setString(_themeModeKey, settings.themeMode.name);
    final narrator = settings.lastNarratorId;
    if (narrator == null) {
      await _prefs.remove(_narratorKey);
    } else {
      await _prefs.setString(_narratorKey, narrator);
    }
    await _prefs.setBool(_promptsKey, settings.showPrompts);
    await _prefs.setString(_limitKey, settings.storageLimit.name);
    await _prefs.setString(_downloadKey, settings.downloadPolicy.name);
    await _setOrRemove(elderPersonKey, settings.elderPersonId);
    await _setOrRemove(elderSetByKey, settings.elderSetByName);
    await _prefs.setBool(_remindersKey, settings.remindersOn);
    await _prefs.setStringList(_kindsOffKey, [...settings.reminderKindsOff]);
    await _prefs.setInt(_timeKey, settings.reminderMinutes);
    await _prefs.setBool(_namesKey, settings.reminderNames);
    await _prefs.setBool(_pushKey, settings.pushStories);
  }
}
