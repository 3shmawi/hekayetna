import 'dart:async';
import 'dart:io';

import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/recording/data/audio_file_picker.dart';
import 'package:family_stories/features/recording/data/audio_format.dart';
import 'package:family_stories/features/recording/data/draft_store.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:just_audio/just_audio.dart';

/// Reads how long an audio file plays; `null` when it can't be played.
typedef AudioDurationProbe = Future<Duration?> Function(String path);

/// Turns a recording the user picked from their phone into a finished draft,
/// so it goes through the same save screen as a recorded take: same title,
/// people and "who can listen", same upload. Nothing leaves the phone here.
///
/// Checks, in order, before anything is kept: the format (by extension),
/// the size (the bucket's 100 MB limit), then that it really plays. A file
/// that fails a check leaves no draft and no copy behind.
class AudioFileImporter {
  AudioFileImporter({
    required this.drafts,
    this.probe = probeWithJustAudio,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final DraftStore drafts;
  final AudioDurationProbe probe;
  final DateTime Function() _now;

  /// Imports [file] as a new finished draft, with [narratorPersonId] and
  /// [topic] when the record screen already had them.
  Future<Result<StoryDraft>> import(
    PickedAudioFile file, {
    String? narratorPersonId,
    String? topic,
    String? aboutPersonId,
  }) => guard(
    () => _import(
      file,
      narratorPersonId: narratorPersonId,
      topic: topic,
      aboutPersonId: aboutPersonId,
    ),
    retries: 0,
    // A 100 MB copy from slow storage can take a while.
    timeout: const Duration(minutes: 2),
  );

  Future<StoryDraft> _import(
    PickedAudioFile file, {
    String? narratorPersonId,
    String? topic,
    String? aboutPersonId,
  }) async {
    final format = AudioFormat.fromPath(file.name);
    if (format == null) {
      throw const AudioFileFailure(AudioFileFailureReason.unsupportedType);
    }
    final size = file.sizeBytes;
    if (size != null && size > AudioFormat.maxBytes) {
      throw const AudioFileFailure(AudioFileFailureReason.tooLarge);
    }

    final now = _now();
    final id = 'upload-${now.millisecondsSinceEpoch}';
    final reserved = await drafts.newSegmentPath(id);
    final path = _withExtension(reserved, format.extension);
    final copy = File(path);
    try {
      await _copy(file, copy);
      final copied = await copy.length();
      if (copied == 0) {
        throw const AudioFileFailure(AudioFileFailureReason.unreadable);
      }
      if (copied > AudioFormat.maxBytes) {
        throw const AudioFileFailure(AudioFileFailureReason.tooLarge);
      }
      final duration = await probe(path);
      if (duration == null || duration <= Duration.zero) {
        throw const AudioFileFailure(AudioFileFailureReason.unreadable);
      }
      final draft = StoryDraft(
        id: id,
        segments: [
          DraftSegment(
            path: path,
            durationMs: duration.inMilliseconds,
            closed: true,
          ),
        ],
        status: DraftStatus.finished,
        narratorPersonId: narratorPersonId,
        topic: topic,
        sourceFileName: file.name,
        aboutPersonId: aboutPersonId,
        createdAt: now,
        updatedAt: now,
      );
      await drafts.save(draft);
      return draft;
    } on Object {
      // Leave nothing behind for a file that can't be used.
      if (copy.existsSync()) await copy.delete();
      rethrow;
    }
  }

  /// Copies the picked bytes, stopping as soon as they pass the size limit
  /// (a platform that didn't report the size can't fill the phone).
  static Future<void> _copy(PickedAudioFile file, File target) async {
    await target.parent.create(recursive: true);
    final sink = target.openWrite();
    var written = 0;
    try {
      await for (final chunk in file.openRead()) {
        written += chunk.length;
        if (written > AudioFormat.maxBytes) {
          throw const AudioFileFailure(AudioFileFailureReason.tooLarge);
        }
        sink.add(chunk);
      }
    } finally {
      await sink.close();
    }
  }

  /// [path] with its extension replaced by [extension] (the store reserves
  /// paths for recorded WAV segments).
  static String _withExtension(String path, String extension) {
    final slash = path.lastIndexOf('/');
    final dot = path.lastIndexOf('.');
    final stem = dot > slash ? path.substring(0, dot) : path;
    return '$stem.$extension';
  }
}

/// Reads the duration with just_audio (the same engine that plays stories),
/// so a file it can't open is refused before the user fills in the form.
Future<Duration?> probeWithJustAudio(String path) async {
  final player = AudioPlayer();
  try {
    return await player.setFilePath(path);
  } on Object {
    return null;
  } finally {
    unawaited(player.dispose());
  }
}
