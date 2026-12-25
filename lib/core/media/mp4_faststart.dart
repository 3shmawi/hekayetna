/// Moves an MP4's index (`moov`) in front of its audio (`mdat`), so a
/// listener's player can start after the first few KB (spec 13). Android's
/// `MediaMuxer` always writes the index at the end.
library;

import 'dart:io';
import 'dart:typed_data';

/// The index of the app's own recordings is a few hundred KB at most; more
/// than this is not a file the app made.
const int _maxMoov = 16 * 1024 * 1024;

/// Boxes that hold the chunk offset tables, outermost first.
const _containers = {'moov', 'trak', 'mdia', 'minf', 'stbl'};

class _Box {
  const _Box(this.type, this.start, this.size, this.header);
  final String type;
  final int start;
  final int size;
  final int header;
}

/// Rewrites the file at [path] so `moov` comes before `mdat`. Returns false
/// when nothing had to change. Throws a [FormatException], leaving the file
/// as it was, when it isn't a well-formed MP4. The audio is streamed, never
/// held in memory.
Future<bool> faststart(String path) async {
  final file = File(path);
  final length = await file.length();
  final input = await file.open();
  List<_Box> boxes;
  Uint8List moov;
  int moovStart;
  int mdatStart;
  try {
    boxes = await _topLevel(input, length);
    final moovBoxes = boxes.where((b) => b.type == 'moov').toList();
    final mdat = boxes.where((b) => b.type == 'mdat').toList();
    if (moovBoxes.length != 1 || mdat.isEmpty) {
      throw const FormatException('not an mp4 with one moov and audio');
    }
    final index = moovBoxes.single;
    mdatStart = mdat.first.start;
    moovStart = index.start;
    if (moovStart < mdatStart) return false;
    if (index.size > _maxMoov) {
      throw const FormatException('moov is too large');
    }
    await input.setPosition(index.start);
    moov = await input.read(index.size);
    if (moov.length != index.size) {
      throw const FormatException('truncated moov');
    }
  } finally {
    await input.close();
  }

  // Everything from the first mdat up to the old moov moves forward by the
  // size of moov; anything behind moov stays where it was.
  _shiftOffsets(
    ByteData.sublistView(moov),
    0,
    moov.length,
    from: mdatStart,
    to: moovStart,
    by: moov.length,
    depth: 0,
  );

  final tmp = File('$path.faststart');
  final sink = tmp.openWrite();
  try {
    try {
      Future<void> copy(int start, int end) =>
          sink.addStream(file.openRead(start, end));
      await copy(0, mdatStart);
      sink.add(moov);
      await copy(mdatStart, moovStart);
      final after = moovStart + moov.length;
      if (after < length) await copy(after, length);
    } finally {
      await sink.close();
    }
    if (await tmp.length() != length) {
      throw const FormatException('rewrite changed the size');
    }
    await tmp.rename(path);
  } on Object {
    if (tmp.existsSync()) await tmp.delete();
    rethrow;
  }
  return true;
}

Future<List<_Box>> _topLevel(RandomAccessFile file, int length) async {
  final boxes = <_Box>[];
  var offset = 0;
  while (offset < length) {
    if (length - offset < 8) throw const FormatException('truncated box');
    await file.setPosition(offset);
    final head = await file.read(length - offset < 16 ? length - offset : 16);
    final box = _parse(ByteData.sublistView(head), 0, length - offset);
    boxes.add(_Box(box.type, offset, box.size, box.header));
    offset += box.size;
  }
  return boxes;
}

/// The box at [at], which has [available] bytes before its parent ends.
_Box _parse(ByteData data, int at, int available) {
  var size = data.getUint32(at);
  final type = String.fromCharCodes([
    for (var i = 4; i < 8; i++) data.getUint8(at + i),
  ]);
  var header = 8;
  if (size == 1) {
    if (available < 16 || data.lengthInBytes < at + 16) {
      throw const FormatException('truncated large box');
    }
    // A negative value here is an unsigned size past 2^63.
    size = data.getInt64(at + 8);
    header = 16;
  } else if (size == 0) {
    size = available; // runs to the end of its parent
  }
  if (size < header || size > available) {
    throw const FormatException('box size out of range');
  }
  return _Box(type, at, size, header);
}

/// Adds [by] to every chunk offset in [from]..[to] inside the box at [start].
void _shiftOffsets(
  ByteData data,
  int start,
  int end, {
  required int from,
  required int to,
  required int by,
  required int depth,
}) {
  if (depth > 8) throw const FormatException('boxes nested too deep');
  var offset = start;
  while (offset < end) {
    if (end - offset < 8) throw const FormatException('truncated box');
    final box = _parse(data, offset, end - offset);
    final body = offset + box.header;
    final boxEnd = offset + box.size;
    if (_containers.contains(box.type)) {
      _shiftOffsets(
        data,
        body,
        boxEnd,
        from: from,
        to: to,
        by: by,
        depth: depth + 1,
      );
    } else if (box.type == 'stco' || box.type == 'co64') {
      final wide = box.type == 'co64';
      final width = wide ? 8 : 4;
      if (boxEnd - body < 8) throw const FormatException('short offset table');
      final count = data.getUint32(body + 4);
      if (count > (boxEnd - body - 8) ~/ width) {
        throw const FormatException('offset table is cut off');
      }
      for (var i = 0; i < count; i++) {
        final at = body + 8 + i * width;
        final value = wide ? data.getInt64(at) : data.getUint32(at);
        if (value < from || value >= to) continue;
        final moved = value + by;
        if (wide) {
          data.setInt64(at, moved);
        } else if (moved <= 0xFFFFFFFF) {
          data.setUint32(at, moved);
        } else {
          throw const FormatException('offset does not fit in stco');
        }
      }
    }
    offset = boxEnd;
  }
}
