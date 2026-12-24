import 'dart:typed_data';

/// A box: 32-bit size (or the 64-bit form), type, body.
List<int> box(String type, List<int> body, {bool large = false}) => [
  ...u32(large ? 1 : 8 + body.length),
  ...type.codeUnits,
  if (large) ...u64(16 + body.length),
  ...body,
];

List<int> u32(int v) => (ByteData(4)..setUint32(0, v)).buffer.asUint8List();

List<int> u64(int v) => (ByteData(8)..setInt64(0, v)).buffer.asUint8List();

/// A chunk offset table: `stco`, or `co64` when [wide].
List<int> offsets(List<int> values, {bool wide = false}) =>
    box(wide ? 'co64' : 'stco', [
      ...u32(0),
      ...u32(values.length),
      for (final v in values) ...wide ? u64(v) : u32(v),
    ]);

List<int> moov(List<int> table) =>
    box('moov', box('trak', box('mdia', box('minf', box('stbl', table)))));

/// A small MP4 the way Android writes it: the index last. The audio is
/// [audio] bytes, with a chunk offset at its start and middle.
List<int> slowMp4({int audio = 64, bool wide = false, bool large = false}) {
  final head = box('ftyp', 'M4A mp42'.codeUnits);
  final data = List<int>.generate(audio, (i) => i % 251);
  final mdat = box('mdat', data, large: large);
  final start = head.length + (large ? 16 : 8);
  return [
    ...head,
    ...mdat,
    ...moov(offsets([start, start + audio ~/ 2], wide: wide)),
  ];
}
