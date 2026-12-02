import 'package:family_stories/features/recording/domain/waveform_builder.dart';
import 'package:record/record.dart';

/// One segment file of microphone capture. The `record` plugin implements
/// this; tests fake it, so rotation, pause and recovery are unit-testable
/// without a microphone.
/// Why capture ended without the app asking for it.
enum SegmentStopReason {
  /// A call, Siri or another app took the microphone.
  interruption,

  /// The input went away (headphones unplugged).
  routeChange,

  /// Capture or encoding failed.
  error,
}

/// PCM format of a segment: sample rate and channel count (16-bit always).
class SegmentFormat {
  const SegmentFormat({required this.sampleRate, required this.channels});

  /// Speech quality for new takes: 16 kHz mono, about 32 KB/s.
  static const speech = SegmentFormat(sampleRate: 16000, channels: 1);

  final int sampleRate;
  final int channels;
}

abstract class SegmentRecorder {
  /// Capture ended on its own. Stops the app asked for never appear here.
  Stream<SegmentStopReason> get unexpectedStops;

  /// Loudness 0..1 about every 100 ms while capturing.
  Stream<double> get levels;
  Future<bool> hasPermission();

  /// Starts capture into [path]. [format] defaults to [SegmentFormat.speech];
  /// a draft that already has segments passes its own format so the joiner
  /// never sees mixed rates.
  Future<void> start(String path, {SegmentFormat? format});

  /// Closes the current segment file and returns its path (null when the
  /// platform produced nothing).
  Future<String?> stop();
  Future<void> dispose();
}

/// Real capture via the `record` plugin, one file per segment.
class RecordSegmentRecorder implements SegmentRecorder {
  RecordSegmentRecorder({AudioRecorder? recorder})
    : _recorder = recorder ?? AudioRecorder();

  final AudioRecorder _recorder;

  /// WAV PCM 16-bit. `record` 7.2.0 (record_platform_interface 2.2.0)
  /// defaults to 44.1 kHz and 2 channels; `sampleRate` and `numChannels` are
  /// honoured by the Android WAV encoder and the iOS capture session
  /// (verified in record_android 2.3.0 and record_darwin 2.0.0), so new takes
  /// use [SegmentFormat.speech]. The record plugin has no ADTS encoder on
  /// either platform, hence WAV. Its interruption and audio-route defaults are
  /// both `pause`, which is what the spec wants.
  static RecordConfig configFor(SegmentFormat format) => RecordConfig(
    encoder: AudioEncoder.wav,
    sampleRate: format.sampleRate,
    numChannels: format.channels,
  );

  @override
  Stream<SegmentStopReason> get unexpectedStops => _recorder
      .onStopped()
      .where((s) => s.reason != RecordStopReason.stop)
      .map(
        (s) => switch (s.reason) {
          RecordStopReason.interruption => SegmentStopReason.interruption,
          RecordStopReason.routeChange => SegmentStopReason.routeChange,
          RecordStopReason.stop ||
          RecordStopReason.error => SegmentStopReason.error,
        },
      );

  @override
  Stream<double> get levels => _recorder
      .onAmplitudeChanged(const Duration(milliseconds: 100))
      .map((a) => levelFromDecibels(a.current));

  @override
  Future<bool> hasPermission() => _recorder.hasPermission();

  @override
  Future<void> start(String path, {SegmentFormat? format}) =>
      _recorder.start(configFor(format ?? SegmentFormat.speech), path: path);

  @override
  Future<String?> stop() => _recorder.stop();

  @override
  Future<void> dispose() => _recorder.dispose();
}
