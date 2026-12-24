import 'package:family_stories/core/media/audio_library.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Records what the screens ask of the audio library.
class FakeLibrary implements AudioLibrary {
  FakeLibrary([AudioShelf? initial])
    : shelf = ValueNotifier(
        initial == null ? const AsyncValue.loading() : AsyncValue.data(initial),
      );

  @override
  final ValueNotifier<AsyncValue<AudioShelf>> shelf;
  final calls = <String>[];

  @override
  Future<void> pin(PinScope scope, [String id = '']) async =>
      calls.add('pin ${scope.name} $id'.trim());

  @override
  Future<void> unpin(PinScope scope, [String id = '']) async =>
      calls.add('unpin ${scope.name} $id'.trim());

  @override
  Future<void> removeFromPhone(String storyId) async =>
      calls.add('remove $storyId');

  @override
  Future<void> removeDownloaded() async => calls.add('removeDownloaded');

  @override
  Future<void> refresh() async => calls.add('refresh');

  @override
  Future<void> settingsChanged() async => calls.add('settings');

  @override
  Future<void> ensure(String storyId) async => calls.add('ensure $storyId');

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
