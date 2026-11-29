import 'dart:async';

import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the app's page in the system Settings. Replaced in tests.
@visibleForTesting
Future<bool> Function(Uri uri) settingsLauncher = launchUrl;

/// Whether this platform can open the app's own Settings page with a plain
/// URL (`app-settings:` on iOS). Android needs a package-details intent,
/// which no dependency here provides, so it gets the message only.
bool get canOpenAppSettings => defaultTargetPlatform == TargetPlatform.iOS;

/// Tells the user the microphone is off and, where possible, takes them to
/// Settings. Never a silent return: a denied microphone is the most common
/// reason the record button "does nothing".
Future<void> showMicPermissionDenied(BuildContext context) {
  final s = context.l10n;
  return showAppSheet<void>(
    context,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: EdgeInsets.all(AppDimens.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(s.micPermissionTitle, style: AppTextStyles.headline),
            ),
            SizedBox(height: AppDimens.sm),
            Text(s.micPermissionBody, style: AppTextStyles.body),
            SizedBox(height: AppDimens.lg),
            if (canOpenAppSettings)
              AppButton.primary(
                key: const Key('mic_open_settings'),
                label: s.openSettings,
                onPressed: () {
                  unawaited(settingsLauncher(Uri.parse('app-settings:')));
                  Navigator.pop(sheet);
                },
              )
            else
              AppButton.secondary(
                key: const Key('mic_dismiss'),
                label: s.done,
                onPressed: () => Navigator.pop(sheet),
              ),
          ],
        ),
      ),
    ),
  );
}
