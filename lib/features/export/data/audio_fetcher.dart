import 'dart:async';
import 'dart:io';

import 'package:family_stories/features/export/data/export_cancel.dart';
import 'package:http/http.dart' as http;

/// Downloads one recording for an export. It goes around the offline
/// library, so pins and the space limit don't change.
abstract class AudioFetcher {
  /// False when the file could not be fetched whole. [url] carries a token:
  /// it is never logged, stored or reported.
  Future<bool> fetch(String url, File target, ExportCancel cancel);
}

class HttpAudioFetcher implements AudioFetcher {
  HttpAudioFetcher({
    http.Client Function()? client,
    this.stall = const Duration(seconds: 60),
  }) : _client = client ?? http.Client.new;

  final http.Client Function() _client;

  /// Longest wait for the next piece.
  final Duration stall;

  @override
  Future<bool> fetch(String url, File target, ExportCancel cancel) async {
    final client = _client();
    // Closing the client is what stops a request under way.
    unawaited(cancel.cancelled.then((_) => client.close()));
    RandomAccessFile? out;
    try {
      final request = http.Request('GET', Uri.parse(url));
      final response = await client.send(request).timeout(stall);
      if (response.statusCode != 200 || cancel.isCancelled) return false;
      out = await target.open(mode: FileMode.write);
      var bytes = 0;
      // Piece by piece onto disk; waiting for each write holds the stream.
      await for (final chunk in response.stream.timeout(stall)) {
        if (cancel.isCancelled) return false;
        await out.writeFrom(chunk);
        bytes += chunk.length;
      }
      final expected = response.contentLength;
      return bytes > 0 && (expected == null || bytes == expected);
    } on Object {
      // The error's text holds the URL: it goes nowhere.
      return false;
    } finally {
      await out?.close();
      client.close();
    }
  }
}
