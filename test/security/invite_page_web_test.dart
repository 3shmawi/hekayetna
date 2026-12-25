import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:family_stories/features/family/domain/invite_code.dart';
import 'package:flutter_test/flutter_test.dart';

/// `website/j.html` opens invite links for people without the app. Its
/// address carries the invite code, so it must load nothing from anywhere,
/// send nothing, and treat the address as hostile.
void main() {
  final html = File('website/j.html').readAsStringSync();
  final csp = RegExp(
    'http-equiv="Content-Security-Policy" content="([^"]+)"',
  ).firstMatch(html)![1]!;
  final script = RegExp(
    '<script>(.*)</script>',
    dotAll: true,
  ).firstMatch(html)![1]!;
  final style = RegExp(
    '<style>(.*)</style>',
    dotAll: true,
  ).firstMatch(html)![1]!;

  String hash(String text) =>
      "'sha256-${base64.encode(sha256.convert(utf8.encode(text)).bytes)}'";

  test('the policy allows only the page itself, by hash', () {
    expect(csp, contains("default-src 'none'"));
    expect(csp, contains('script-src ${hash(script)};'));
    expect(csp, contains('style-src ${hash(style)};'));
    expect(csp, contains("base-uri 'none'"));
    expect(csp, contains("form-action 'none'"));
    expect(csp, isNot(contains('unsafe')));
    expect(csp, isNot(contains('http')));
  });

  test('asks for no indexing and sends no referrer', () {
    expect(html, contains('name="referrer" content="no-referrer"'));
    expect(html, contains('name="robots" content="noindex,nofollow"'));
  });

  test('has no external address and no way to send data', () {
    expect(RegExp('https?://').hasMatch(html), isFalse);
    expect(RegExp(r'''(src|action)\s*=''').hasMatch(html), isFalse);
    expect(html, isNot(contains('@import')));
    expect(html, isNot(contains('url(')));
    for (final api in [
      'fetch(',
      'XMLHttpRequest',
      'sendBeacon',
      'WebSocket',
      'localStorage',
      'document.cookie',
      'innerHTML',
      'outerHTML',
      'insertAdjacentHTML',
      'document.write',
      'eval(',
    ]) {
      expect(script, isNot(contains(api)), reason: api);
    }
  });

  test('checks codes with the same alphabet as the app', () {
    final alphabet = RegExp(
      r'var SHORT = /\^\[(\w+)\]\{7\}\$/;',
    ).firstMatch(script)![1]!;
    for (var unit = 48; unit <= 90; unit++) {
      final c = String.fromCharCode(unit);
      expect(
        alphabet.contains(c),
        InviteCode.parse('222222$c') != null,
        reason: c,
      );
    }
    expect(script, contains('familystories://join/'));
  });
}
