import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The app's fonts, chosen per app idea and bundled in assets/fonts (no
/// runtime download). Latin text uses [latin]; Arabic characters fall back
/// to [arabic] automatically, so mixed text renders correctly.
abstract final class AppFonts {
  static const latin = 'IBM Plex Sans';

  /// Headings stay on the body family at heavier weights (spec 11).
  static const String display = latin;
  static const arabic = 'IBM Plex Sans Arabic';

  /// Brand display face (English): ONLY for the app name, the Home section
  /// titles (spec 11), the Family tab's title and the name in its person
  /// sheet (spec 20).
  static const brandDisplay = 'Fraunces';

  /// Brand display face (Arabic, Ruqaa): the same places as [brandDisplay].
  static const brandDisplayArabic = 'Aref Ruqaa';

  /// Kept as aliases so screens read the same names; both are IBM Plex Sans.
  static const String authBody = latin;
  static const String authDisplay = display;

  /// Open Font License texts, shown on the app's licenses page.
  static const _licenseAssets = <String>[
    'assets/fonts/IBMPlexSans/LICENSE.txt',
    'assets/fonts/IBMPlexSansArabic/LICENSE.txt',
    'assets/fonts/Fraunces/LICENSE.txt',
    'assets/fonts/ArefRuqaa/LICENSE.txt',
  ];

  static void registerLicenses() {
    if (_licenseAssets.isEmpty) return;
    LicenseRegistry.addLicense(() async* {
      for (final asset in _licenseAssets) {
        final text = await rootBundle.loadString(asset);
        yield LicenseEntryWithLineBreaks(const ['fonts'], text);
      }
    });
  }
}
