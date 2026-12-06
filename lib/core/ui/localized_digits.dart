import 'dart:ui' show Locale;

/// Replaces 0-9 in [s] with Arabic-Indic digits when [locale] is Arabic;
/// otherwise returns [s] unchanged (Latin digits for English).
String localizedDigits(String s, Locale locale) {
  if (locale.languageCode != 'ar') return s;
  final out = StringBuffer();
  for (final unit in s.codeUnits) {
    out.writeCharCode(unit >= 0x30 && unit <= 0x39 ? unit + 0x0630 : unit);
  }
  return out.toString();
}
