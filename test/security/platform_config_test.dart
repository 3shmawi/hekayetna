import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Native configuration that must stay secure in every release.
void main() {
  group('Android', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();

    test('does not allow cleartext (http) traffic', () {
      expect(manifest, isNot(contains('usesCleartextTraffic="true"')));
    });

    test('release builds are not debuggable', () {
      expect(manifest, isNot(contains('android:debuggable="true"')));
    });

    test('declares the microphone foreground service and its permissions', () {
      for (final permission in [
        'RECORD_AUDIO',
        'FOREGROUND_SERVICE',
        'FOREGROUND_SERVICE_MICROPHONE',
        'POST_NOTIFICATIONS',
      ]) {
        expect(manifest, contains('android.permission.$permission'));
      }
      final service = RegExp(
        '<service[^>]*ForegroundService"[^>]*>',
        dotAll: true,
      ).firstMatch(manifest)?.group(0);
      expect(service, isNotNull);
      expect(service, contains('android:foregroundServiceType="microphone"'));
      expect(service, contains('android:exported="false"'));
    });

    test('the on-device database stays out of backups', () {
      expect(
        manifest,
        contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
      );
      expect(
        manifest,
        contains('android:fullBackupContent="@xml/backup_rules"'),
      );
      final rules = File(
        'android/app/src/main/res/xml/data_extraction_rules.xml',
      ).readAsStringSync();
      const exclude = '<exclude domain="file" path="local"/>';
      expect(exclude.allMatches(rules), hasLength(2)); // cloud and transfer
      expect(
        File(
          'android/app/src/main/res/xml/backup_rules.xml',
        ).readAsStringSync(),
        contains(exclude),
      );
    });

    test('recordings and upload tasks stay out of backups', () {
      const uploaderDb = 'com.bbflight.background_downloader.db';
      final excludes = [
        '<exclude domain="file" path="audio"/>',
        for (final suffix in ['', '-wal', '-shm', '-journal'])
          '<exclude domain="database" path="$uploaderDb$suffix"/>',
      ];
      final transfer = File(
        'android/app/src/main/res/xml/data_extraction_rules.xml',
      ).readAsStringSync();
      final backup = File(
        'android/app/src/main/res/xml/backup_rules.xml',
      ).readAsStringSync();
      for (final exclude in excludes) {
        expect(exclude.allMatches(transfer), hasLength(2), reason: exclude);
        expect(backup, contains(exclude));
      }
    });

    test('reminder receivers are private; no exact alarms', () {
      for (final name in [
        'ScheduledNotificationReceiver',
        'ScheduledNotificationBootReceiver',
      ]) {
        final receiver = RegExp(
          '<receiver[^>]*$name"[^>]*>',
          dotAll: true,
        ).firstMatch(manifest)?.group(0);
        expect(receiver, contains('android:exported="false"'), reason: name);
      }
      expect(manifest, isNot(contains('SCHEDULE_EXACT_ALARM')));
      expect(manifest, isNot(contains('USE_EXACT_ALARM')));
      expect(
        File('android/app/src/main/res/raw/keep.xml').readAsStringSync(),
        contains('@drawable/ic_stat_reminder'),
      );
    });

    test('only the launcher activity is exported', () {
      final exported = RegExp('android:exported="true"').allMatches(manifest);
      expect(exported.length, 1);
    });
  });

  group('iOS', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();

    test('App Transport Security is not disabled', () {
      final arbitraryLoads = RegExp(
        r'<key>NSAllowsArbitraryLoads</key>\s*<true/>',
      );
      expect(arbitraryLoads.hasMatch(plist), isFalse);
    });

    test('the on-device database can be excluded from backups', () {
      final delegate = File('ios/Runner/AppDelegate.swift').readAsStringSync();
      expect(delegate, contains('"excludeFromBackup"'));
      expect(delegate, contains('isExcludedFromBackup = true'));
    });

    // new_project.sh adds these; its patch once failed silently on
    // flavorizr's indented Info.plist, so they are checked here.
    bool has(String key, String value) => RegExp(
      '<key>${RegExp.escape(key)}</key>\\s*${RegExp.escape(value)}',
    ).hasMatch(plist);

    test('declares exempt encryption (no export question per build)', () {
      expect(has('ITSAppUsesNonExemptEncryption', '<false/>'), isTrue);
    });

    test('the custom scheme opens the app (deep links)', () {
      expect(has('FlutterDeepLinkingEnabled', '<true/>'), isTrue);
      expect(plist, contains('<string>familystories</string>'));
    });

    test('ships a privacy manifest in the Runner target', () {
      final manifest = File('ios/Runner/PrivacyInfo.xcprivacy');
      expect(manifest.existsSync(), isTrue);
      final xml = manifest.readAsStringSync();
      // No tracking (no ad SDKs); add NSPrivacyTrackingDomains if that changes.
      expect(
        RegExp(r'<key>NSPrivacyTracking</key>\s*<false/>').hasMatch(xml),
        isTrue,
      );
      expect(xml, contains('NSPrivacyCollectedDataTypeProductInteraction'));
      expect(xml, contains('NSPrivacyAccessedAPICategoryUserDefaults'));
      // Only files in the Resources build phase reach the app bundle.
      final project = File(
        'ios/Runner.xcodeproj/project.pbxproj',
      ).readAsStringSync();
      expect(project, contains('PrivacyInfo.xcprivacy in Resources'));
    });

    test('records in the background with a clear microphone reason', () {
      expect(
        RegExp(
          r'<key>UIBackgroundModes</key>\s*<array>\s*<string>audio</string>'
          r'\s*</array>',
        ).hasMatch(plist),
        isTrue,
      );
      expect(plist, contains('<key>NSMicrophoneUsageDescription</key>'));
      for (final lang in ['en', 'ar']) {
        final strings = File(
          'ios/Runner/$lang.lproj/InfoPlist.strings',
        ).readAsStringSync();
        expect(strings, contains('NSMicrophoneUsageDescription'));
      }
      final project = File(
        'ios/Runner.xcodeproj/project.pbxproj',
      ).readAsStringSync();
      expect(project, contains('InfoPlist.strings in Resources'));
    });

    // Apple rejects the upload (90683) when a plugin's code can ask for photos
    // and this text is missing, even if the app never asks.
    test('says why it uses photos, in both languages', () {
      const key = 'NSPhotoLibraryUsageDescription';
      expect(plist, matches(RegExp('<key>$key</key>\\s*<string>.{20,}<')));
      for (final lang in ['en', 'ar']) {
        final strings = File(
          'ios/Runner/$lang.lproj/InfoPlist.strings',
        ).readAsStringSync();
        expect(strings, matches(RegExp('"$key" = ".{20,}";')), reason: lang);
      }
    });

    test('declares English and Arabic', () {
      expect(
        RegExp(
          r'<key>CFBundleLocalizations</key>\s*<array>\s*<string>en</string>'
          r'\s*<string>ar</string>',
        ).hasMatch(plist),
        isTrue,
      );
    });
  });
}
