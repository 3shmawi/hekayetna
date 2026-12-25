import 'dart:io';

/// The files of exports, all in the cache directory, so the system never
/// backs them up and may clear them:
/// - `<temp>/exports/<name>.zip`: the finished file;
/// - `<temp>/exports/job-<n>/`: a running export (downloads, half a ZIP);
/// - `<temp>/share_plus/*.zip`: the copy Android's share sheet makes.
class ExportFiles {
  ExportFiles({required this.temporary, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final Future<Directory> Function() temporary;
  final DateTime Function() _clock;

  /// How long a finished file is kept.
  static const keep = Duration(hours: 24);

  var _jobs = 0;

  Future<Directory> root() async =>
      Directory('${(await temporary()).path}/exports');

  /// A fresh directory for one run.
  Future<Directory> newJob() async {
    final name = 'job-${_clock().microsecondsSinceEpoch}-${_jobs++}';
    return Directory('${(await root()).path}/$name')
      ..createSync(recursive: true);
  }

  Future<List<File>> _shared() async {
    final dir = Directory('${(await temporary()).path}/share_plus');
    if (!dir.existsSync()) return const [];
    return [
      for (final file in dir.listSync().whereType<File>())
        if (file.path.endsWith('.zip')) file,
    ];
  }

  /// Everything, at the start of an export and at sign-out.
  Future<void> wipe() async {
    (await _shared()).forEach(_delete);
    _delete(await root());
  }

  /// At app start: half-made files go, finished ones after [keep].
  Future<void> purgeStale() async {
    final before = _clock().subtract(keep);
    bool old(File f) => f.statSync().modified.isBefore(before);
    (await _shared()).where(old).forEach(_delete);
    final dir = await root();
    if (!dir.existsSync()) return;
    for (final entry in dir.listSync()) {
      if (entry is! File || old(entry)) _delete(entry);
    }
  }

  static void delete(FileSystemEntity entity) => _delete(entity);

  /// Already gone is fine.
  static void _delete(FileSystemEntity entity) {
    try {
      if (entity.existsSync()) entity.deleteSync(recursive: true);
    } on FileSystemException {
      // Tried again at the next start.
    }
  }
}
