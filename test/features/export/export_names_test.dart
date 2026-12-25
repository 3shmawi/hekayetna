import 'dart:convert';

import 'package:family_stories/features/export/data/export_names.dart';
import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('keeps Arabic and ordinary titles', () {
    expect(safeFileName('أول أم علي'), 'أول أم علي');
    expect(safeFileName("Sitto's Om Ali (1958)"), "Sitto's Om Ali (1958)");
  });

  test('hostile titles become safe names', () {
    final cases = {
      '../../etc/passwd': 'etc passwd',
      r'..\..\windows\system32': 'windows system32',
      r'a<b>c:d"e/f\g|h?i*j': 'a b c d e f g h i j',
      'bad\u0000name\u0007\u009F': 'badname',
      'song\u202Egpj.exe': 'songgpj.exe',
      '\u200F\u2066حكاية\u2069\u200E\uFEFF': 'حكاية',
      'line\nbreak\ttab': 'line break tab',
      'trailing dots...  ': 'trailing dots',
      '.hidden': 'hidden',
      'CON': '_CON',
      'com1.txt': '_com1.txt',
      'lone ${String.fromCharCode(0xD800)} surrogate': 'lone surrogate',
      '': 'story',
      '   . .. ': 'story',
      '///': 'story',
    };
    for (final MapEntry(key: input, value: expected) in cases.entries) {
      expect(safeFileName(input), expected, reason: jsonEncode(input));
    }
  });

  test('cuts at 80 without splitting an emoji or a family emoji', () {
    const family = '👨‍👩‍👧‍👦';

    final ascii = safeFileName('a' * 500);
    final emoji = safeFileName('${'a' * 79}🌙🌙');
    final joined = safeFileName(family * 40);
    final arabic = safeFileName('ح' * 500);

    expect(ascii.length, 80);
    expect(emoji, 'a' * 79 + '🌙');
    expect(joined.characters.every((c) => c == family), isTrue);
    expect(utf8.encode(joined).length, lessThanOrEqualTo(maxNameBytes));
    expect(arabic.runes.length, maxNameLength);
  });

  test('entry and archive names', () {
    expect(audioEntryName(7, 'A/B', 'm4a'), 'audio/007 - A B.m4a');
    expect(audioEntryName(1234, '', 'wav'), 'audio/1234 - story.wav');
    expect(audioExtension('x/y/z.MP3'), 'mp3');
    expect(audioExtension('x.part'), 'm4a');
    expect(audioExtension('x.m4a/../..'), 'm4a');
    expect(
      archiveFileName('Hekayetna', '../Ash:mawy', DateTime(2026, 1, 5)),
      'Hekayetna - Ash mawy - 2026-01-05.zip',
    );
    expect(
      archiveFileName('Hekayetna', 'x' * 300, DateTime(2026, 1, 5)),
      endsWith(' - 2026-01-05.zip'),
    );
  });
}
