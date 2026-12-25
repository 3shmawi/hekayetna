/// File names made from what members typed (titles, the family name): safe
/// on Windows, macOS, Android and iOS. Pure.
library;

import 'dart:convert';

import 'package:flutter/widgets.dart' show StringCharacters;

/// The longest name, in code points, and in UTF-8 bytes (file systems stop
/// at 255; the number prefix and extension need the rest).
const int maxNameLength = 80;
const int maxNameBytes = 200;

/// Characters no file name may hold on one of the systems.
final _reserved = RegExp(r'[<>:"/\\|?*]');

/// Control characters, line separators and the invisible marks that change
/// the reading direction or hide text (`song\u202Excj.exe`). The joiners
/// (U+200C, U+200D) stay: Persian words and emoji need them.
final _invisible = RegExp(
  '[\u0000-\u001F\u007F-\u009F\u00AD\u061C\u180E\u200B\u200E\u200F'
  '\u2028\u2029\u202A-\u202E\u2060-\u2064\u2066-\u206F\uFEFF\uFFF9-\uFFFF]',
);

/// Device names Windows refuses, with or without an extension.
final _device = RegExp(
  r'^(con|prn|aux|nul|com[0-9¹²³]|lpt[0-9¹²³])(\..*)?$',
  caseSensitive: false,
);

/// [input] as a file name (without extension); [fallback] when nothing is
/// left.
String safeFileName(String input, {String fallback = 'story'}) {
  // A lone surrogate is not text: UTF-8 cannot hold it.
  final text = String.fromCharCodes(
    input.runes.where((r) => r < 0xD800 || r > 0xDFFF),
  );
  final cleaned = text
      .replaceAll(RegExp(r'[\t\r\n]'), ' ')
      .replaceAll(_invisible, '')
      .replaceAll(_reserved, ' ')
      .replaceAll(RegExp(r'\s+'), ' ');
  // Whole characters only, so an emoji is never cut in half.
  final kept = StringBuffer();
  var length = 0;
  var bytes = 0;
  for (final character in _trim(cleaned).characters) {
    length += character.runes.length;
    bytes += utf8.encode(character).length;
    if (length > maxNameLength || bytes > maxNameBytes) break;
    kept.write(character);
  }
  final name = _trim(kept.toString());
  if (name.isEmpty) return fallback;
  return _device.hasMatch(name) ? '_$name' : name;
}

/// No leading dot (hidden files, `..`), no trailing dot or space (Windows
/// drops them).
String _trim(String s) =>
    s.replaceAll(RegExp(r'^[\s.]+'), '').replaceAll(RegExp(r'[\s.]+$'), '');

/// `audio/007 - Title.m4a`. The number keeps names unique.
String audioEntryName(int number, String title, String extension) =>
    'audio/${'$number'.padLeft(3, '0')} - ${safeFileName(title)}.$extension';

/// The extension of a stored or local audio path, `m4a` when there is none
/// to trust.
String audioExtension(String path) {
  final ext = path.split('.').last.toLowerCase();
  return RegExp(r'^[a-z0-9]{1,5}$').hasMatch(ext) && ext != 'part'
      ? ext
      : 'm4a';
}

/// `Hekayetna - The Ashmawy family - 2026-12-24.zip`.
String archiveFileName(String appName, String familyName, DateTime date) {
  String two(int n) => '$n'.padLeft(2, '0');
  final day = '${date.year}-${two(date.month)}-${two(date.day)}';
  // The date always survives a very long family name.
  final head = safeFileName(
    '$appName - ${safeFileName(familyName, fallback: '')}',
    fallback: 'stories',
  ).characters.take(60).toString();
  return '${safeFileName('$head - $day')}.zip';
}
