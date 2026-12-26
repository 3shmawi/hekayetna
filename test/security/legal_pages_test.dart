import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

/// `website/privacy.html` and `website/terms.html`, linked from Settings and
/// the store listings: they load nothing from anywhere, and say the same in
/// both languages.
void main() {
  String part(String html, String tag) =>
      RegExp('<$tag>(.*)</$tag>', dotAll: true).firstMatch(html)![1]!;
  String hash(String text) =>
      "'sha256-${base64.encode(sha256.convert(utf8.encode(text)).bytes)}'";
  List<String> ids(String html) => [
    for (final m in RegExp('<h2 id="([^"]+)">').allMatches(html)) m[1]!,
  ];

  for (final name in ['privacy.html', 'terms.html']) {
    group(name, () {
      final html = File('website/$name').readAsStringSync();

      test('the policy allows only the page itself, by hash', () {
        final csp = RegExp(
          'http-equiv="Content-Security-Policy" content="([^"]+)"',
        ).firstMatch(html)![1]!;
        expect(csp, contains("default-src 'none'"));
        expect(csp, contains('script-src ${hash(part(html, 'script'))};'));
        expect(csp, contains('style-src ${hash(part(html, 'style'))};'));
        expect(csp, isNot(contains('unsafe')));
        expect(csp, isNot(contains('http')));
      });

      test('has no external address, form or tracker', () {
        expect(RegExp('https?://').hasMatch(html), isFalse);
        expect(RegExp(r'\ssrc\s*=|<form|<iframe').hasMatch(html), isFalse);
      });

      test('has the same sections in English and Arabic', () {
        final all = ids(html);
        final english = all.where((id) => !id.startsWith('ar-')).toList();
        final arabic = all.where((id) => id.startsWith('ar-')).toList();
        expect(english, isNotEmpty);
        expect(arabic, [for (final id in english) 'ar-$id']);
        expect('<li>'.allMatches(html).length.isEven, isTrue);
        expect(all.toSet().length, all.length);
      });

      test('every link inside the site leads somewhere', () {
        final links = RegExp('href="([^":,]+)"').allMatches(html);
        expect(links, isNotEmpty);
        for (final link in links) {
          final [file, id] = link[1]!.split('#');
          final page = file.isEmpty
              ? html
              : File('website/$file').readAsStringSync();
          expect(page, contains('id="$id"'), reason: link[1]);
        }
      });
    });
  }

  test('the privacy policy has what Google Play and Apple ask for', () {
    final html = File('website/privacy.html').readAsStringSync();
    expect(html, contains('<h1>Privacy policy</h1>'));
    expect(html, contains('mailto:'));
    expect(
      ids(html),
      containsAll([
        'who',
        'collect',
        'services',
        'keep',
        'delete',
        'rights',
        'safety',
      ]),
    );
  });
}
