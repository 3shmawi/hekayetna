import 'package:family_stories/core/media/transfer_remote.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Stories extends Mock implements StoryRepository {}

class _Client extends Mock implements SupabaseClient {}

class _Storage extends Mock implements SupabaseStorageClient {}

class _Bucket extends Mock implements StorageFileApi {}

Story _story({
  String title = 'Om Ali',
  String createdBy = 'u1',
  String audioPath = 'sp/u1/s1/a.m4a',
  StoryVisibility visibility = StoryVisibility.private,
}) => Story(
  id: 's1',
  spaceId: 'sp',
  title: title,
  visibility: visibility,
  audioPath: audioPath,
  durationSeconds: 9,
  createdBy: createdBy,
  createdAt: DateTime(2026),
  narratorIds: const ['p1'],
);

void main() {
  late _Stories stories;
  late _Client client;
  late _Bucket bucket;
  late SupabaseTransferRemote remote;

  setUpAll(() => registerFallbackValue(_story()));

  setUp(() {
    stories = _Stories();
    client = _Client();
    bucket = _Bucket();
    final storage = _Storage();
    when(() => client.storage).thenReturn(storage);
    when(() => storage.from('story-audio')).thenReturn(bucket);
    remote = SupabaseTransferRemote(
      stories: stories,
      client: client,
      userId: 'u1',
    );
    when(
      () => stories.createStory(any()),
    ).thenAnswer((i) async => Success(i.positionalArguments.single as Story));
    when(
      () => stories.updateStory(any()),
    ).thenAnswer((i) async => Success(i.positionalArguments.single as Story));
  });

  void onServer(Story? story) => when(
    () => stories.getStory('s1'),
  ).thenAnswer((_) async => Success(story));

  test('creates a story the server does not have', () async {
    onServer(null);

    expect(await remote.saveStory(_story()), isA<Success<Story>>());

    verify(() => stories.createStory(any())).called(1);
    verifyNever(() => stories.updateStory(any()));
  });

  test('a row an earlier try left is completed, not copied', () async {
    onServer(_story());

    await remote.saveStory(_story());

    verify(() => stories.createStory(any())).called(1); // idempotent by id
    verifyNever(() => stories.updateStory(any()));
  });

  test('details changed since are written over it', () async {
    onServer(_story());

    await remote.saveStory(_story(title: 'New'));

    verify(() => stories.updateStory(any())).called(1);
    verifyNever(() => stories.createStory(any()));
  });

  for (final (name, existing) in [
    ('another member made it', _story(createdBy: 'u2')),
    ('it points at other audio', _story(audioPath: 'sp/u1/s1/a.wav')),
  ]) {
    test('a row that is not ours is a conflict: $name', () async {
      onServer(existing);

      final result = await remote.saveStory(_story());

      expect((result as Failed<Story>).failure, isA<ConflictFailure>());
      verifyNever(() => stories.createStory(any()));
    });
  }

  test('a failed read is passed on', () async {
    when(
      () => stories.getStory('s1'),
    ).thenAnswer((_) async => const Failed(NetworkFailure()));

    final result = await remote.saveStory(_story());

    expect((result as Failed<Story>).failure, isA<NetworkFailure>());
  });

  test('asks for a signed upload URL in the audio bucket', () async {
    when(() => bucket.createSignedUploadUrl('p/a.m4a')).thenAnswer(
      (_) async => const SignedUploadURLResponse(
        signedUrl: 'https://x/upload?token=t',
        path: 'p/a.m4a',
        token: 't',
      ),
    );

    final result = await remote.signedUploadUrl('p/a.m4a');

    expect((result as Success<String>).value, 'https://x/upload?token=t');
  });

  test('size and delete use the story repository', () async {
    when(
      () => stories.audioSize('p'),
    ).thenAnswer((_) async => const Success(5));
    when(
      () => stories.deleteAudio('p'),
    ).thenAnswer((_) async => const Success<void>(null));

    expect((await remote.storedSize('p') as Success<int?>).value, 5);
    expect(await remote.deleteObject('p'), isA<Success<void>>());
  });
}
