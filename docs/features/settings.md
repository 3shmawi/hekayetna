# Feature: settings (language & theme)

## What it does
Lets the user choose the app language (device default, English, Arabic) and
theme (system, light, dark). Choices apply instantly and are saved on the
device. Arabic switches the whole UI to right-to-left.

Layout (the iOS settings look): groups of compact rows on cards, each
group's name above it in small muted bold (`SettingsSectionHeader`,
`SettingsGroup`, `SettingsRow` in `widgets/settings_tiles.dart`). A row has
an icon, its label at the start, the current value at the end and a chevron
(mirrors in RTL) when it opens something.
- **Appearance:** Language and Theme show the current choice and open a
  sheet to pick (`showSettingsChoice`, `SettingsChoiceRow` with a check).
  Closing the sheet changes nothing.
- **Storage** (only with the `audio_cache` flag, spec 14): opens
  `/settings/storage` (`storage_page.dart` / `storage_view.dart`): space
  used, the limit (500 MB, 1 GB default, 2 GB, 5 GB), Keep everything,
  Download automatically (Wi-Fi default, Wi-Fi and mobile data, Never) and
  Remove downloaded stories (asks once). Limit and policy are saved on the
  device; Keep everything is a pin in the local database.
- **Your stories** (only with the `export_archive` flag, signed in): opens
  `/settings/export`; see [export.md](export.md).
- **Reminders** (only with the `memories` flag, spec 15): opens
  `/settings/reminders`; see [memories.md](memories.md).
- **Elder mode** (only with the `elder_mode` flag, spec 08): asks whose
  phone this is and turns on the two-button app; see
  [elder_mode.md](elder_mode.md). Kept on this phone only.
- **About:** the version (reads left to right in Arabic too, `1.2.3 (45)`),
  the privacy policy and terms (the `website/` pages, `LegalLinks` in
  `lib/core/legal/legal_links.dart`; hidden until the website has an https
  address) and open-source licenses (Flutter's licenses page).

## Architecture (simple, state: riverpod)
- Model: `lib/features/settings/data/app_settings.dart`
- Repository: `lib/features/settings/data/settings_repository.dart` (SharedPreferences)
- State holder: `lib/features/settings/presentation/` (Riverpod (Notifier))
- UI: `settings_view.dart` is pure UI (state in, callbacks out);
  `settings_page.dart` connects it to the state holder.
- Route: `/settings` (`AppRoutes.settings`), the fourth tab of the shell.
  Storage, Your stories and Reminders open inside the tab: the tab bar stays
  with Settings selected, the header has a back button, and tapping Settings
  again returns to the Settings root.

## Tests
- Repository: `test/features/settings/data/`
- State holder: `test/features/settings/presentation/`
- View: `test/features/settings/presentation/settings_view_test.dart`
- Legal links: `test/core/legal/legal_links_test.dart`
- Integration: `integration_test/app_test.dart` (home → settings → Arabic)
