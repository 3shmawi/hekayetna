import 'dart:ui';

import 'package:family_stories/core/ui/app_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Arabic locale maps 0-9 to Arabic-Indic digits', () {
    expect(localizedDigits('3:40 / 12:04', const Locale('ar')), '٣:٤٠ / ١٢:٠٤');
    expect(localizedDigits('0123456789', const Locale('ar')), '٠١٢٣٤٥٦٧٨٩');
  });

  test('English locale and non-digits are unchanged', () {
    expect(localizedDigits('3:40', const Locale('en')), '3:40');
    expect(localizedDigits('abc حكاية', const Locale('ar')), 'abc حكاية');
    expect(localizedDigits('', const Locale('ar')), '');
  });
}
