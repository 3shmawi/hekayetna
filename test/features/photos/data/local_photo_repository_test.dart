import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/sync/sync_engine.dart';
import 'package:family_stories/features/photos/data/local_photo_repository.dart';
import 'package:family_stories/features/photos/data/models.dart';
import 'package:family_stories/features/photos/data/photo_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/sync_fakes.dart';

class _Remote extends Mock implements PhotoRepository {}

Map<String, dynamic> _row(String id, {List<String> people = const []}) => {
  'id': id,
  'space_id': 'sp',
  'image_path': 'sp/u1/$id.jpg',
  'caption': "'; drop table <script> \u202E",
  'approx_date_label': null,
  'visibility': 'family',
  'uploaded_by': 'u1',
  'photo_people': [
    for (final p in people) {'person_id': p},
  ],
};

void main() {
  late LocalStore store;
  late FakeSyncRemote server;
  late SyncEngine engine;
  late _Remote remote;
  late LocalPhotoRepository repo;

  setUpAll(() => registerFallbackValue(Photo.fromJson(_row('x'))));

  setUp(() {
    store = memoryStore();
    server = FakeSyncRemote()
      ..put(RowKind.photo, _row('a', people: ['p1']))
      ..put(RowKind.photo, _row('b'));
    engine = SyncEngine(store: store, remote: server, userId: 'u1');
    remote = _Remote();
    repo = LocalPhotoRepository(engine: engine, remote: remote);
  });

  tearDown(() async {
    await pumpEventQueue(); // let the engine finish opening
    await engine.dispose();
    await store.close();
  });

  test('lists from the phone, by person too (AC-1)', () async {
    expect(await repo.listPhotos('sp').unwrap(), hasLength(2));
    final ofPerson = await repo.listPhotos('sp', personId: 'p1').unwrap();

    expect(ofPerson.single.id, 'a');
    expect(ofPerson.single.caption, _row('a')['caption']);
    verifyNever(
      () => remote.listPhotos(any(), personId: any(named: 'personId')),
    );
  });

  test('a new photo is on the phone at once', () async {
    await repo.listPhotos('sp');
    final photo = Photo.fromJson(_row('c'));
    when(
      () => remote.createPhoto(any()),
    ).thenAnswer((_) async => Success(photo));
    server.put(RowKind.photo, _row('c'));

    await repo.createPhoto(photo).unwrap();

    expect(await repo.listPhotos('sp').unwrap(), hasLength(3));
  });

  test('a photo that could not be uploaded is not kept', () async {
    await repo.listPhotos('sp');
    when(
      () => remote.createPhoto(any()),
    ).thenAnswer((_) async => const Failed(NetworkFailure()));

    await repo.createPhoto(Photo.fromJson(_row('c')));

    expect(await repo.listPhotos('sp').unwrap(), hasLength(2));
  });

  test('a Photo row round-trips', () {
    final row = _row('a', people: ['p1', 'p2']);

    expect(Photo.fromJson(row).toRow(), row);
  });

  test('a deleted photo leaves the phone', () async {
    await repo.listPhotos('sp');
    final photo = Photo.fromJson(_row('b'));
    when(
      () => remote.deletePhoto(any()),
    ).thenAnswer((_) async => const Success(null));
    server.remove(RowKind.photo, 'b');

    await repo.deletePhoto(photo).unwrap();

    expect((await repo.listPhotos('sp').unwrap()).single.id, 'a');
  });

  test('a refused delete keeps the photo', () async {
    await repo.listPhotos('sp');
    when(
      () => remote.deletePhoto(any()),
    ).thenAnswer((_) async => const Failed(NetworkFailure()));

    await repo.deletePhoto(Photo.fromJson(_row('b')));

    expect(await repo.listPhotos('sp').unwrap(), hasLength(2));
  });
}
