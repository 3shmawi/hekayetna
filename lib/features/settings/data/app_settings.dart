import 'package:family_stories/core/media/download_plan.dart';
import 'package:family_stories/core/notifications/reminder_planner.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// The user's app-wide preferences.
@immutable
class AppSettings {
  const AppSettings({
    this.locale,
    this.themeMode = ThemeMode.system,
    this.lastNarratorId,
    this.showPrompts = true,
    this.storageLimit = StorageLimit.gb1,
    this.downloadPolicy = DownloadPolicy.wifi,
    this.elderPersonId,
    this.elderSetByName,
    this.remindersOn = true,
    this.reminderKindsOff = const {},
    this.reminderMinutes = kDefaultReminderMinutes,
    this.reminderNames = false,
    this.pushStories = true,
  });

  /// `null` means "follow the device language".
  final Locale? locale;
  final ThemeMode themeMode;

  /// The person who narrated the last recording; the Record screen starts
  /// with them (spec 04).
  final String? lastNarratorId;

  /// Whether the Record screen shows the "Ask her / him" question card.
  final bool showPrompts;

  /// How much space stories may take on this phone (spec 14).
  final StorageLimit storageLimit;

  /// "Download automatically" (spec 14).
  final DownloadPolicy downloadPolicy;

  /// Elder mode (spec 08): whose phone this is, and who set it up. Device
  /// only, never synced; both null while the mode is off.
  final String? elderPersonId;
  final String? elderSetByName;

  /// Reminders (spec 15): the master switch, the kinds switched off (their
  /// slugs), the time of day in minutes and whether notifications name
  /// people (off by default, D1).
  final bool remindersOn;
  final Set<String> reminderKindsOff;
  final int reminderMinutes;
  final bool reminderNames;

  /// "New stories shared with me" (spec 17): off takes this phone off the
  /// push list.
  final bool pushStories;

  AppSettings copyWith({
    ValueGetter<Locale?>? locale,
    ThemeMode? themeMode,
    ValueGetter<String?>? lastNarratorId,
    bool? showPrompts,
    StorageLimit? storageLimit,
    DownloadPolicy? downloadPolicy,
    ValueGetter<String?>? elderPersonId,
    ValueGetter<String?>? elderSetByName,
    bool? remindersOn,
    Set<String>? reminderKindsOff,
    int? reminderMinutes,
    bool? reminderNames,
    bool? pushStories,
  }) {
    return AppSettings(
      locale: locale != null ? locale() : this.locale,
      themeMode: themeMode ?? this.themeMode,
      lastNarratorId: lastNarratorId != null
          ? lastNarratorId()
          : this.lastNarratorId,
      showPrompts: showPrompts ?? this.showPrompts,
      storageLimit: storageLimit ?? this.storageLimit,
      downloadPolicy: downloadPolicy ?? this.downloadPolicy,
      elderPersonId: elderPersonId != null
          ? elderPersonId()
          : this.elderPersonId,
      elderSetByName: elderSetByName != null
          ? elderSetByName()
          : this.elderSetByName,
      remindersOn: remindersOn ?? this.remindersOn,
      reminderKindsOff: reminderKindsOff ?? this.reminderKindsOff,
      reminderMinutes: reminderMinutes ?? this.reminderMinutes,
      reminderNames: reminderNames ?? this.reminderNames,
      pushStories: pushStories ?? this.pushStories,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppSettings &&
          other.locale == locale &&
          other.themeMode == themeMode &&
          other.lastNarratorId == lastNarratorId &&
          other.showPrompts == showPrompts &&
          other.storageLimit == storageLimit &&
          other.downloadPolicy == downloadPolicy &&
          other.elderPersonId == elderPersonId &&
          other.elderSetByName == elderSetByName &&
          other.remindersOn == remindersOn &&
          setEquals(other.reminderKindsOff, reminderKindsOff) &&
          other.reminderMinutes == reminderMinutes &&
          other.reminderNames == reminderNames &&
          other.pushStories == pushStories;

  @override
  int get hashCode => Object.hash(
    locale,
    themeMode,
    lastNarratorId,
    showPrompts,
    storageLimit,
    downloadPolicy,
    elderPersonId,
    elderSetByName,
    remindersOn,
    Object.hashAllUnordered(reminderKindsOff),
    reminderMinutes,
    reminderNames,
    pushStories,
  );
}
