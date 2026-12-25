import 'package:flutter/foundation.dart';

/// Where a story's words are (spec 10).
enum TranscriptStatus { queued, processing, ready, failed }

/// One line and when it is said.
@immutable
class TranscriptSegment {
  const TranscriptSegment({
    required this.startMs,
    required this.endMs,
    required this.text,
  });

  /// Null for anything that isn't a line with a time: the text comes from an
  /// outside service.
  static TranscriptSegment? tryParse(Object? json) {
    if (json case {
      'startMs': final num start,
      'endMs': final num end,
      'text': final String text,
    } when start >= 0 && text.trim().isNotEmpty) {
      return TranscriptSegment(
        startMs: start.toInt(),
        endMs: end.toInt(),
        text: text,
      );
    }
    return null;
  }

  final int startMs;
  final int endMs;
  final String text;

  Duration get start => Duration(milliseconds: startMs);

  Map<String, Object> toJson() => {
    'startMs': startMs,
    'endMs': endMs,
    'text': text,
  };
}

/// The words of one story, and what this member may do about them.
@immutable
class StoryWords {
  const StoryWords({
    this.status,
    this.segments = const [],
    this.familyEnabled = false,
    this.isCreator = false,
    this.optedOut = false,
  });

  /// The shape the `story_words` function answers, also used for the copy
  /// kept on the phone.
  factory StoryWords.fromJson(Map<String, dynamic> j) {
    final segments = j['segments'];
    return StoryWords(
      status: TranscriptStatus.values.asNameMap()[j['status']],
      segments: [
        if (segments is List)
          for (final s in segments) ?TranscriptSegment.tryParse(s),
      ],
      familyEnabled: j['family_enabled'] == true,
      isCreator: j['is_creator'] == true,
      optedOut: j['opted_out'] == true,
    );
  }

  /// Null when the story has no words and none are on the way.
  final TranscriptStatus? status;
  final List<TranscriptSegment> segments;

  /// The family has words turned on.
  final bool familyEnabled;
  final bool isCreator;

  /// Only ever true for the creator.
  final bool optedOut;

  /// Whether there is something to open.
  bool get hasPage => status != null;

  Map<String, Object?> toJson() => {
    'status': status?.name,
    'segments': [for (final s in segments) s.toJson()],
    'family_enabled': familyEnabled,
    'is_creator': isCreator,
    'opted_out': optedOut,
  };
}

/// What Settings and the story menu need to know about a family.
@immutable
class TranscriptionSettings {
  const TranscriptionSettings({
    this.available = false,
    this.providerName = '',
    this.enabled = false,
    this.isOwner = false,
    this.hasWords = false,
  });

  factory TranscriptionSettings.fromJson(Map<String, dynamic> j) =>
      TranscriptionSettings(
        available: j['available'] == true,
        providerName: j['provider_name'] as String? ?? '',
        enabled: j['enabled'] == true,
        isOwner: j['is_owner'] == true,
        hasWords: j['has_words'] == true,
      );

  /// A transcription service is configured on the server. False until the
  /// owner sets one up: then nothing about turning it on is shown.
  final bool available;

  /// The service's name, shown before consent.
  final String providerName;
  final bool enabled;
  final bool isOwner;

  /// Some story has words (only told to the owner).
  final bool hasWords;
}

/// A story whose words match a search, at the first matching line.
@immutable
class WordsHit {
  const WordsHit({
    required this.storyId,
    required this.startMs,
    required this.snippet,
  });

  final String storyId;
  final int startMs;
  final String snippet;
}
