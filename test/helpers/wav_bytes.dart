import 'dart:typed_data';

/// A PCM 16-bit WAV file of [ms] milliseconds of silence, with a real
/// 44-byte header (for recorder, joiner and draft-rebuild tests).
Uint8List wavBytes(int ms, {int sampleRate = 44100, int channels = 1}) {
  final blockAlign = channels * 2;
  final pcm = sampleRate * blockAlign * ms ~/ 1000;
  final d = ByteData(44 + pcm);
  void tag(int o, String t) {
    for (var i = 0; i < 4; i++) {
      d.setUint8(o + i, t.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  d.setUint32(4, 36 + pcm, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  d
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, channels, Endian.little)
    ..setUint32(24, sampleRate, Endian.little)
    ..setUint32(28, sampleRate * blockAlign, Endian.little)
    ..setUint16(32, blockAlign, Endian.little)
    ..setUint16(34, 16, Endian.little);
  tag(36, 'data');
  d.setUint32(40, pcm, Endian.little);
  return d.buffer.asUint8List();
}
