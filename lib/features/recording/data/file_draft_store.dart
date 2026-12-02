import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/features/recording/data/draft_store.dart';
import 'package:family_stories/features/recording/data/wav_repair.dart';
import 'package:family_stories/features/stories/data/models.dart';

/// JSON index in the app documents directory. Segment files live in a
/// per-draft directory beside it; the index is what makes an interrupted
/// session recoverable: on launch the
/// app lists drafts and offers to continue. Device/OS limits (force-stop
/// mid-write, storage reclamation) are documented in docs/architecture.md and
/// verified on real devices before being claimed.
class FileDraftStore implements DraftStore {
  FileDraftStore({required this.directoryPath});

  final String directoryPath;

  /// Extension of every segment file. record 7.2.0 has no ADTS encoder, so
  /// the spec's fallback applies: WAV (PCM 16-bit, 44.1 kHz mono) segments
  /// on both platforms. Revisit if a future record version adds ADTS.
  static const segmentExtension = '.wav';

  Directory _draftDir(String draftId) => Directory('$directoryPath/$draftId');

  /// Last segment index issued per draft this session. Combined with the
  /// on-disk scan so reservations stay unique even before the recorder has
  /// created the file; after a restart the disk scan takes over.
  final _reservedSegments = <String, int>{};

  File get _indexFile => File('$directoryPath/drafts.json');

  /// Every index read-modify-write goes through this chain, so concurrent
  /// callers (the 5 s flush is not awaited) can never lose each other's
  /// update.
  Future<void> _tail = Future<void>.value();

  Future<T> _serialized<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  @override
  Future<List<StoryDraft>> list() => _serialized(() async {
    try {
      return await _readIndex();
    } on Object catch (error, stack) {
      // Unreadable (I/O): behave as empty for display, never crash recording.
      // Callers that write go through _readIndex and see the error instead.
      unawaited(Monitoring.captureException(error, stack));
      return <StoryDraft>[];
    }
  });

  /// Parses the index entry by entry. A bad entry is skipped and reported
  /// (the error only, no draft content). A file that is not a JSON list is
  /// moved aside as `drafts.json.bad-<timestamp>` and the index is rebuilt
  /// from the draft directories on disk. Throws on I/O errors so nothing is
  /// ever written from a failed read.
  Future<List<StoryDraft>> _readIndex() async {
    final file = _indexFile;
    if (!file.existsSync()) return [];
    final text = await file.readAsString();
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
      if (decoded is! List) throw const FormatException('index is not a list');
    } on FormatException catch (error, stack) {
      unawaited(Monitoring.captureException(error, stack));
      return await _quarantineAndRebuild(file);
    }
    final drafts = <StoryDraft>[];
    for (final j in decoded) {
      try {
        drafts.add(StoryDraft.fromJson(Map<String, dynamic>.from(j as Map)));
        // fromJson can throw TypeError/ArgumentError/FormatException.
      } on Object catch (error, stack) {
        unawaited(Monitoring.captureException(error, stack));
      }
    }
    return drafts..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  Future<List<StoryDraft>> _quarantineAndRebuild(File file) async {
    final stamp = DateTime.now().millisecondsSinceEpoch;
    await file.rename('${file.path}.bad-$stamp');
    final rebuilt = await _scanDisk();
    await _write(rebuilt);
    return rebuilt;
  }

  /// Rebuilds drafts from `<directory>/<draftId>/seg-NNN-*.wav`. Durations
  /// come from each file's own WAV header (rate, channels, bits); drafts come
  /// back `interrupted` so the user is offered to continue or save them.
  Future<List<StoryDraft>> _scanDisk() async {
    final root = Directory(directoryPath);
    if (!root.existsSync()) return [];
    final drafts = <StoryDraft>[];
    await for (final entity in root.list()) {
      if (entity is! Directory) continue;
      final id = entity.uri.pathSegments.where((e) => e.isNotEmpty).last;
      final files = <File>[];
      await for (final f in entity.list()) {
        if (f is File &&
            RegExp(r'seg-\d+-.*\.wav$').hasMatch(f.uri.pathSegments.last)) {
          files.add(f);
        }
      }
      files.sort((a, b) => a.path.compareTo(b.path));
      final segments = <DraftSegment>[];
      var updated = DateTime.fromMillisecondsSinceEpoch(0);
      for (final f in files) {
        final stat = f.statSync();
        final layout = await WavRepair.layout(f);
        if (layout == null) continue;
        final bytesPerSecond =
            layout.sampleRate * layout.channels * layout.bitsPerSample ~/ 8;
        if (bytesPerSecond <= 0) continue;
        if (stat.modified.isAfter(updated)) updated = stat.modified;
        segments.add(
          DraftSegment(
            path: f.path,
            durationMs: layout.dataBytes * 1000 ~/ bytesPerSecond,
            closed: true,
          ),
        );
      }
      if (segments.isEmpty) continue;
      drafts.add(
        StoryDraft(
          id: id,
          segments: segments,
          status: DraftStatus.interrupted,
          updatedAt: updated,
        ),
      );
    }
    return drafts..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  @override
  Future<StoryDraft?> get(String id) async {
    final all = await list();
    for (final d in all) {
      if (d.id == id) return d;
    }
    return null;
  }

  @override
  Future<void> save(StoryDraft draft) => _serialized(() async {
    final all = await _readIndex();
    all
      ..removeWhere((d) => d.id == draft.id)
      ..add(draft);
    await _write(all);
  });

  @override
  Future<String> newSegmentPath(String draftId) async {
    final dir = _draftDir(draftId);
    await dir.create(recursive: true);
    var maxIndex = _reservedSegments[draftId] ?? 0;
    await for (final entity in dir.list()) {
      final match = RegExp(
        r'^seg-(\d+)-',
      ).firstMatch(entity.uri.pathSegments.last);
      if (match != null) {
        final index = int.parse(match.group(1)!);
        if (index > maxIndex) maxIndex = index;
      }
    }
    final next = maxIndex + 1;
    _reservedSegments[draftId] = next;
    final stamp = DateTime.now().millisecondsSinceEpoch;
    return '${dir.path}/seg-${next.toString().padLeft(3, '0')}-$stamp$segmentExtension';
  }

  @override
  Future<void> delete(String id) => _serialized(() async {
    final all = await _readIndex();
    final draft = all.where((d) => d.id == id).firstOrNull;
    all.removeWhere((d) => d.id == id);
    await _write(all);
    if (draft != null) {
      for (final segment in draft.segments) {
        final f = File(segment.path);
        if (f.existsSync()) await f.delete();
      }
      final dir = _draftDir(id);
      if (dir.existsSync()) await dir.delete(recursive: true);
    }
  });

  static int _tmpCounter = 0;

  Future<void> _write(List<StoryDraft> drafts) async {
    final file = _indexFile;
    await file.create(recursive: true);
    // Write-then-rename so a crash mid-write never leaves a torn index.
    // A unique name per write: nothing else ever shares the tmp file.
    final tmp = File('${file.path}.${_tmpCounter++}.tmp');
    await tmp.writeAsString(jsonEncode([for (final d in drafts) d.toJson()]));
    await tmp.rename(file.path);
  }
}
