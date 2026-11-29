import 'dart:async';

import 'package:family_stories/features/recording/data/audio_format.dart';
import 'package:file_picker/file_picker.dart';

/// An audio file the user picked: what `AudioFileImporter` needs to check
/// and copy it.
class PickedAudioFile {
  const PickedAudioFile({
    required this.name,
    required this.sizeBytes,
    required this.openRead,
  });

  /// The file's name as the user sees it (shown on the save screen).
  final String name;

  /// Size in bytes, or `null` when the platform couldn't tell.
  final int? sizeBytes;

  /// Reads the file's bytes (a local file or the platform's stream).
  final Stream<List<int>> Function() openRead;
}

/// Opens the system file picker for one audio file. Returns `null` when the
/// user cancels. A thin wrapper so the import logic is tested without a
/// platform picker.
abstract interface class AudioFilePicker {
  Future<PickedAudioFile?> pick();
}

/// [AudioFilePicker] on the `file_picker` package (iOS document picker,
/// Android storage access framework: no extra permissions needed).
class SystemAudioFilePicker implements AudioFilePicker {
  const SystemAudioFilePicker();

  @override
  Future<PickedAudioFile?> pick() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: AudioFormat.extensions,
    );
    if (file == null) return null;
    return PickedAudioFile(
      name: file.name,
      sizeBytes: file.lengthSync() ?? await file.length(),
      openRead: file.readAsByteStream,
    );
  }
}
