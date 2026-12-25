import 'package:family_stories/features/family/domain/invite_code.dart';
import 'package:family_stories/features/family/domain/invite_text.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const code = '7K4QM9X';
  const uuid = '123e4567-e89b-12d3-a456-426614174000';

  group('extractInviteCode', () {
    test('finds the one code in what people paste', () {
      const inputs = [
        code,
        ' 7k4-qm9x ',
        '7K4 QM9X',
        'familystories://join/7K4QM9X',
        'familystories://j/7K4QM9X',
        'https://hekayetna.app/j/7K4QM9X',
        'https://hekayetna.app/join/7k4qm9x?utm=1',
        'Join our family: https://hekayetna.app/j/7K4QM9X.',
        'Join us (code 7K4-QM9X) familystories://join/7K4QM9X',
        'كود الدعوة: 7K4-QM9X',
        'كود الدعوة:7K4QM9Xيا ماما',
        'الكود \u200f7K4-QM9X\u200f بتاعنا',
        'الكود ٧K٤-QM٩X',
        'code 7K4–QM9X',
        'your code is 7k4-qm9x, grandma',
        'GRANDMA please use 7K4-QM9X in the familyApp',
      ];
      for (final raw in inputs) {
        final found = extractInviteCode(raw)?.value;
        // "GRANDMA" in capitals is itself seven letters of the alphabet.
        if (raw.startsWith('GRANDMA')) {
          expect(found, isNull, reason: raw);
        } else {
          expect(found, code, reason: raw);
        }
      }
      expect(extractInviteCode('use $uuid please')?.value, uuid);
    });

    test('reads the app’s own messages in both languages', () {
      for (final locale in ['en', 'ar']) {
        final l10n = lookupAppLocalizations(Locale(locale));
        for (final message in [
          l10n.inviteMessageCode('7K4-QM9X'),
          l10n.inviteMessageLink('https://hekayetna.app/j/$code'),
          l10n.inviteMessage('familystories://join/$code', '7K4-QM9X'),
        ]) {
          expect(extractInviteCode(message)?.value, code, reason: message);
        }
      }
    });

    test('rejects nothing, junk, several codes and huge text', () {
      final inputs = <String?>[
        null,
        '',
        '   ',
        'hello grandma, how are you today',
        '7K4QM9X and AAAAAAB',
        'https://a.app/j/7K4QM9X or https://a.app/j/AAAAAAB',
        'https://a.app/j/7K4QM9X code AAA-AAAB',
        '7K4QM9XZ',
        'X7K4QM9X',
        'mail me at 7K4QM9X@example.com',
        'https://evil.example/7K4QM9X',
        'see https://evil.example/?c=7K4QM9X',
        'javascript:alert(1)',
        "' OR 1=1 --",
        '<script>alert(1)</script>',
        '../../etc/passwd',
        '7K4QM9O',
        'ask the-team about it',
        'x' * 5000,
        '${'a ' * 1500}7K4-QM9X',
        '\u0000\u0000\u0000',
      ];
      for (final raw in inputs) {
        expect(extractInviteCode(raw), isNull, reason: '$raw');
      }
    });
  });

  test('a link host is used only when it can be a real domain', () {
    const short = ShortInviteCode(code);
    for (final host in [
      null,
      '',
      'example.com',
      'links.example.com',
      'example.org',
      'localhost',
      'https://hekayetna.app',
      'hekayetna.app/x',
      'hekayetna.app:8080',
      'user@hekayetna.app',
      'hekayetna',
      '127.0.0.1',
    ]) {
      expect(InviteLinks.webLink(short, host: host), isNull, reason: '$host');
      expect(InviteLinks.link(short, host: host), 'familystories://join/$code');
    }
    expect(
      InviteLinks.link(short, host: ' Hekayetna.App '),
      'https://hekayetna.app/j/$code',
    );
  });
}
