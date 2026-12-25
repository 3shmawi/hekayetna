import 'dart:io';
import 'dart:typed_data';

import 'package:family_stories/core/media/waveform_from_wav.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/wav_bytes.dart';

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('waveform_'));
  tearDown(() => dir.deleteSync(recursive: true));

  /// A WAV whose samples are [value] for sample i.
  File wav(int ms, int Function(int i, int total) value) {
    final bytes = wavBytes(ms);
    final data = ByteData.sublistView(bytes);
    final total = (bytes.length - 44) ~/ 2;
    for (var i = 0; i < total; i++) {
      data.setInt16(44 + i * 2, value(i, total), Endian.little);
    }
    return File('${dir.path}/a.wav')..writeAsBytesSync(bytes);
  }

  test('60 peaks from 0 to 100 that follow the loudness', () async {
    // Silent first half, full scale (negative) second half; over 64 KB so
    // it arrives in several chunks.
    final file = wav(2000, (i, total) => i < total ~/ 2 ? 0 : -32768);

    final bars = await waveformFromWav(file.path);

    expect(bars, hasLength(waveformBars));
    expect(bars!.take(29), everyElement(0));
    expect(bars.skip(31), everyElement(100));
  });

  test('a take shorter than the bar count still fills every bar', () async {
    final file = wav(1, (_, _) => 16384);

    expect(await readWavPeaks(file.path), everyElement(50));
  });

  for (final (name, bytes) in [
    ('empty', <int>[]),
    ('not a wav', 'just some text, long enough to be scanned ....'.codeUnits),
    ('header only', wavBytes(0)),
  ]) {
    test('null for a $name file', () async {
      final file = File('${dir.path}/a.wav')..writeAsBytesSync(bytes);

      expect(await readWavPeaks(file.path), isNull);
    });
  }

  test('null for a missing file', () async {
    expect(await readWavPeaks('${dir.path}/none.wav'), isNull);
  });
}
