import 'package:flutter/services.dart';

/// What compression produced.
class CompressedAudio {
  const CompressedAudio({required this.durationMs, required this.bytes});
  final int durationMs;
  final int bytes;
}

/// Turns a WAV recording into an AAC-LC file in an MP4 container (spec 13).
/// One compression at a time.
abstract class AudioCompressor {
  Future<CompressedAudio> compress(
    String wavPath,
    String outPath, {
    int bitrate = 48000,
  });

  /// Stops the running compression; its [compress] then throws.
  Future<void> cancel();
}

/// The platform encoders: `MediaCodec` on Android, `AVAssetWriter` on iOS
/// (android/.../AudioCompressor.kt, ios/Runner/AudioCompressor.swift).
class NativeAudioCompressor implements AudioCompressor {
  const NativeAudioCompressor();

  static const channel = MethodChannel(
    'com.mohager.hekayetna/audio_compressor',
  );

  @override
  Future<CompressedAudio> compress(
    String wavPath,
    String outPath, {
    int bitrate = 48000,
  }) async {
    final result = await channel.invokeMapMethod<String, Object?>('compress', {
      'wavPath': wavPath,
      'outPath': outPath,
      'bitrate': bitrate,
    });
    final bytes = result?['bytes'];
    final durationMs = result?['durationMs'];
    if (bytes is! int || durationMs is! int || bytes <= 0) {
      throw PlatformException(code: 'bad_result');
    }
    return CompressedAudio(durationMs: durationMs, bytes: bytes);
  }

  @override
  Future<void> cancel() => channel.invokeMethod<void>('cancel');
}
