import 'dart:async';

/// "Stop": asked once, seen by every step of an export.
class ExportCancel {
  final _done = Completer<void>();

  bool get isCancelled => _done.isCompleted;

  Future<void> get cancelled => _done.future;

  void cancel() {
    if (!_done.isCompleted) _done.complete();
  }
}

/// Thrown inside an export that was asked to stop.
class ExportCancelled implements Exception {
  const ExportCancelled();
}
