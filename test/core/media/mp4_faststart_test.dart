import 'dart:io';
import 'dart:typed_data';

import 'package:family_stories/core/media/mp4_faststart.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/mp4_boxes.dart';

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('faststart_'));
  tearDown(() => dir.deleteSync(recursive: true));

  File write(List<int> bytes) =>
      File('${dir.path}/a.m4a')..writeAsBytesSync(bytes);

  int find(List<int> bytes, String type) {
    for (var i = 4; i + 4 <= bytes.length; i++) {
      if (String.fromCharCodes(bytes.sublist(i, i + 4)) == type) return i - 4;
    }
    return -1;
  }

  /// The audio bytes each chunk offset points at.
  List<List<int>> chunks(List<int> bytes, {bool wide = false}) {
    final table = find(bytes, wide ? 'co64' : 'stco');
    final data = ByteData.sublistView(Uint8List.fromList(bytes));
    final count = data.getUint32(table + 12);
    return [
      for (var i = 0; i < count; i++)
        () {
          final at = wide
              ? data.getInt64(table + 16 + i * 8)
              : data.getUint32(table + 16 + i * 4);
          return bytes.sublist(at, at + 4);
        }(),
    ];
  }

  for (final (name, wide, large) in [
    ('stco', false, false),
    ('co64', true, false),
    ('a 64-bit mdat size', false, true),
  ]) {
    test('moves moov to the front and keeps offsets right: $name', () async {
      // Arrange: 200 KB of audio, more than one stream chunk.
      final bytes = slowMp4(audio: 200000, wide: wide, large: large);
      final before = chunks(bytes, wide: wide);
      final file = write(bytes);

      // Act
      final changed = await faststart(file.path);

      // Assert
      final after = file.readAsBytesSync();
      expect(changed, isTrue);
      expect(after.length, bytes.length);
      expect(find(after, 'moov'), lessThan(find(after, 'mdat')));
      expect(chunks(after, wide: wide), before);
      expect(dir.listSync(), hasLength(1)); // no temporary file left
    });
  }

  test('an already fast file is left alone', () async {
    final file = write([
      ...box('ftyp', 'M4A '.codeUnits),
      ...moov(offsets([0])),
      ...box('mdat', [1, 2, 3]),
    ]);
    final before = file.readAsBytesSync();

    expect(await faststart(file.path), isFalse);
    expect(file.readAsBytesSync(), before);
  });

  final ftyp = box('ftyp', 'M4A '.codeUnits);
  final mdat = box('mdat', List.filled(16, 7));
  final hostile = <String, List<int>>{
    'empty': [],
    'not an mp4': 'hello, this is not audio at all'.codeUnits,
    'a box size smaller than its header': [
      ...ftyp,
      ...u32(3),
      ...'mdat'.codeUnits,
    ],
    'a huge box size': [...ftyp, ...u32(0xFFFFFFFF), ...'mdat'.codeUnits, 1, 2],
    'a negative 64-bit size': [
      ...ftyp,
      ...u32(1),
      ...'mdat'.codeUnits,
      ...u64(-5),
    ],
    'a truncated header': [...ftyp, 0, 0, 0],
    'a truncated 64-bit size': [...ftyp, ...u32(1), ...'mdat'.codeUnits, 0],
    'no moov': [...ftyp, ...mdat],
    'no mdat': [
      ...ftyp,
      ...moov(offsets([0])),
    ],
    'two moov': [
      ...ftyp,
      ...mdat,
      ...moov(offsets([0])),
      ...moov(offsets([0])),
    ],
    'a child box past its parent': [
      ...ftyp,
      ...mdat,
      ...box('moov', [...u32(500), ...'trak'.codeUnits]),
    ],
    'an offset table that claims too many entries': [
      ...ftyp,
      ...mdat,
      ...moov(box('stco', [...u32(0), ...u32(0x7FFFFFFF)])),
    ],
    'boxes nested without end': [
      ...ftyp,
      ...mdat,
      ...box(
        'moov',
        List.filled(12, 'trak').fold(<int>[], (inner, t) => box(t, inner)),
      ),
    ],
  };

  for (final MapEntry(key: name, value: bytes) in hostile.entries) {
    test('rejects $name and leaves the file untouched', () async {
      final file = write(bytes);

      await expectLater(faststart(file.path), throwsFormatException);

      expect(file.readAsBytesSync(), bytes);
      expect(dir.listSync(), hasLength(1));
    });
  }
}
