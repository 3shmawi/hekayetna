import 'package:family_stories/core/auth/auth_redirect.dart';

/// Turns what was typed or pasted into the digits of an email code: Arabic
/// and Persian digits become 0-9, and a code inside other text ("your code is
/// 123 456.") is found. Anything longer than the code is cut.
String extractEmailCode(String raw) {
  const length = AuthInput.emailCodeLength;
  final text = toAsciiDigits(
    raw.length > 500 ? raw.substring(0, 500) : raw,
  ).replaceAll(RegExp('[\u200e\u200f\u061c\u202a-\u202e\u2066-\u2069]'), '');
  final whole = RegExp(
    '(?<![0-9])[0-9](?:[ \u00a0-]?[0-9]){${length - 1}}(?![0-9])',
  ).firstMatch(text)?.group(0);
  final digits = (whole ?? text).replaceAll(RegExp('[^0-9]'), '');
  return digits.length > length ? digits.substring(0, length) : digits;
}

/// Arabic-Indic (U+0660…) and Persian (U+06F0…) digits as ASCII ones.
String toAsciiDigits(String text) =>
    text.replaceAllMapped(RegExp('[\u0660-\u0669\u06f0-\u06f9]'), (m) {
      final unit = m[0]!.codeUnitAt(0);
      return '${unit - (unit >= 0x06f0 ? 0x06f0 : 0x0660)}';
    });
