/// An audio file format the app accepts and the `story-audio` storage
/// bucket allows (supabase/migrations/0005_family_storage.sql): the file
/// extension and the content type it is uploaded with.
enum AudioFormat {
  m4a('m4a', 'audio/mp4'),
  mp4('mp4', 'audio/mp4'),
  aac('aac', 'audio/aac'),
  mp3('mp3', 'audio/mpeg'),
  wav('wav', 'audio/wav'),
  webm('webm', 'audio/webm');

  const AudioFormat(this.extension, this.contentType);

  /// Lowercase, without the dot.
  final String extension;

  /// The MIME type sent with the upload.
  final String contentType;

  /// The bucket's size limit (100 MB); larger files are refused before
  /// any copy or upload.
  static const int maxBytes = 100 * 1024 * 1024;

  /// The extensions offered in the file picker.
  static List<String> get extensions => [for (final f in values) f.extension];

  /// The format of [pathOrName] by its extension (case-insensitive), or
  /// `null` when it isn't one the app accepts.
  static AudioFormat? fromPath(String pathOrName) {
    final dot = pathOrName.lastIndexOf('.');
    if (dot < 0 || dot == pathOrName.length - 1) return null;
    final ext = pathOrName.substring(dot + 1).toLowerCase();
    for (final f in values) {
      if (f.extension == ext) return f;
    }
    return null;
  }

  /// The format of a recorded or uploaded take; the app's own recordings
  /// are WAV segments or a single AAC-in-MP4 file, so anything unknown is
  /// treated as M4A (the previous behaviour).
  static AudioFormat ofTake(String path) => fromPath(path) ?? AudioFormat.m4a;
}
