/// The voice strip's bars, read from the recording itself (spec 13), so a
/// restart in the middle of a take no longer loses them.
library;

import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:family_stories/features/recording/data/wav_repair.dart';

/// Bars per story. The database accepts up to 128.
const waveformBars = 60;

/// [waveformBars] peaks, 0 to 100, of the 16-bit PCM WAV at [path], or null
/// when it isn't one. Runs off the UI thread.
Future<List<int>?> waveformFromWav(String path) =>
    Isolate.run(() => readWavPeaks(path));

/// The work of [waveformFromWav]; streamed, so a long take never sits in
/// memory.
Future<List<int>?> readWavPeaks(String path, {int bars = waveformBars}) async {
  final file = File(path);
  final layout = await WavRepair.layout(file);
  if (layout == null || layout.bitsPerSample != 16) return null;
  final samples = layout.dataBytes ~/ 2;
  if (samples <= 0) return null;
  final peaks = List<int>.filled(bars, 0);
  var index = 0;
  int? low; // the first byte of a sample split between two chunks
  void take(int value) {
    final sample = value >= 0x8000 ? value - 0x10000 : value;
    final size = sample.abs();
    final from = index * bars ~/ samples;
    // A take shorter than the bar count stretches each sample over several.
    final to = math.max(from + 1, (index + 1) * bars ~/ samples);
    for (var bar = from; bar < math.min(to, bars); bar++) {
      if (size > peaks[bar]) peaks[bar] = size;
    }
    index++;
  }

  await for (final chunk in file.openRead(
    layout.dataStart,
    layout.dataStart + samples * 2,
  )) {
    final bytes = chunk is Uint8List ? chunk : Uint8List.fromList(chunk);
    var i = 0;
    if (low != null && bytes.isNotEmpty) {
      take(low | (bytes[0] << 8));
      low = null;
      i = 1;
    }
    for (; i + 1 < bytes.length; i += 2) {
      take(bytes[i] | (bytes[i + 1] << 8));
    }
    if (i < bytes.length) low = bytes[i];
  }
  return [for (final p in peaks) (p * 100 / 32768).round().clamp(0, 100)];
}
