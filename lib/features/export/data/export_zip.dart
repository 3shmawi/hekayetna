import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';

/// Writing the file failed; [noSpace] when the phone is full.
class ZipFailure implements Exception {
  const ZipFailure({this.noSpace = false});
  final bool noSpace;

  @override
  String toString() => 'ZipFailure(noSpace: $noSpace)';
}

/// One ZIP being written to disk, entry by entry.
abstract class ZipSession {
  /// Stores the file as it is (audio is already compressed). False when it
  /// can't be opened; nothing was written for it.
  Future<bool> addFile(String path, String name);

  Future<void> addText(String name, String text);

  /// Writes the directory of the ZIP. Without it the file is not a ZIP.
  Future<void> close();

  /// Stops at once. The half-written file is left for the caller to delete.
  Future<void> abort();
}

typedef ZipOpener = Future<ZipSession> Function(String path);

/// `package:archive` in its own isolate: it copies files with synchronous
/// reads and writes, one megabyte at a time, so no recording is ever whole
/// in memory and the screen never stutters.
class IsolateZipSession implements ZipSession {
  IsolateZipSession._();

  late final Isolate _isolate;
  late final SendPort _commands;
  final _replies = ReceivePort();
  final _gone = Completer<void>();
  Completer<Object?>? _waiting;

  static Future<ZipSession> open(String path) async {
    final session = IsolateZipSession._();
    final ready = Completer<Object?>();
    session
      .._waiting = ready
      .._replies.listen(session._onReply);
    session._isolate = await Isolate.spawn(_work, (
      session._replies.sendPort,
      path,
    ), onExit: session._replies.sendPort);
    final port = await ready.future;
    if (port is! SendPort) {
      await session.abort();
      throw const ZipFailure();
    }
    session._commands = port;
    return session;
  }

  /// The isolate's answers; null is the news that it ended.
  void _onReply(Object? message) {
    final waiting = _waiting;
    _waiting = null;
    if (message == null) {
      if (!_gone.isCompleted) _gone.complete();
      _replies.close();
      waiting?.completeError(const ZipFailure());
    } else {
      waiting?.complete(message);
    }
  }

  Future<Object?> _ask(List<Object> command) async {
    if (_gone.isCompleted) throw const ZipFailure();
    final answer = Completer<Object?>();
    _waiting = answer;
    _commands.send(command);
    final reply = await answer.future;
    if (reply case ('failed', final bool noSpace)) {
      throw ZipFailure(noSpace: noSpace);
    }
    return reply;
  }

  @override
  Future<bool> addFile(String path, String name) async =>
      await _ask(['file', path, name]) == true;

  @override
  Future<void> addText(String name, String text) => _ask(['text', name, text]);

  @override
  Future<void> close() async {
    await _ask(['close']);
    await _gone.future;
  }

  @override
  Future<void> abort() async {
    if (_gone.isCompleted) return;
    _isolate.kill(priority: Isolate.immediate);
    await _gone.future;
  }

  static Future<void> _work((SendPort, String) start) async {
    final (replies, path) = start;
    final encoder = ZipFileEncoder();
    final commands = ReceivePort();
    try {
      encoder.create(path);
    } on Object {
      replies.send(const ('failed', false));
      return;
    }
    replies.send(commands.sendPort);
    await for (final message in commands) {
      final command = message as List<Object?>;
      try {
        switch (command[0]) {
          case 'file':
            replies.send(
              _store(encoder, command[1]! as String, command[2]! as String),
            );
          case 'text':
            encoder.addArchiveFile(
              ArchiveFile.bytes(
                command[1]! as String,
                utf8.encode(command[2]! as String),
              ),
            );
            replies.send(true);
          case 'close':
            await encoder.close();
            replies.send(true);
            commands.close();
        }
      } on Object catch (error) {
        // ENOSPC. The error itself names paths, so only this goes back.
        final noSpace =
            error is FileSystemException && error.osError?.errorCode == 28;
        replies.send(('failed', noSpace));
      }
    }
  }

  static bool _store(ZipFileEncoder encoder, String path, String name) {
    final InputFileStream input;
    try {
      input = InputFileStream(path);
    } on FileSystemException {
      return false;
    }
    try {
      encoder.addArchiveFile(
        ArchiveFile.stream(name, input)..compression = CompressionType.none,
      );
    } finally {
      input.closeSync();
    }
    return true;
  }
}
