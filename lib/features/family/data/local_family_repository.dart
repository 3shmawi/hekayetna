import 'dart:async';

import 'package:family_stories/core/ids.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/media/transfer_store.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/sync/outbox_op.dart';
import 'package:family_stories/core/sync/sync_engine.dart';
import 'package:family_stories/features/family/data/family_repository.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/local_story_repository.dart';

/// The family from the on-device database (spec 12). People and
/// relationships can be added and edited offline; joining, inviting,
/// removing a member and changing your name need the server and stay online.
class LocalFamilyRepository implements FamilyRepository {
  LocalFamilyRepository({
    required this.engine,
    required this.remote,
    required this.userId,
  });

  final SyncEngine engine;
  final FamilyRepository remote;
  final String userId;

  LocalStore get _store => engine.store;

  Future<Result<T>> _local<T>(Future<T> Function() action) =>
      localGuard(engine, action);

  Future<FamilySpace?> _space() async {
    final rows = await _store.rows(RowKind.space);
    return rows.isEmpty ? null : FamilySpace.fromJson(rows.first);
  }

  @override
  Future<Result<FamilySpace?>> getMySpace() => _local(_space);

  @override
  Future<Result<List<FamilyMember>>> listMembers(String spaceId) =>
      _local(() async {
        final rows = await _store.rows(RowKind.member, spaceId: spaceId);
        return [for (final r in rows) FamilyMember.fromJson(r)];
      });

  @override
  Future<Result<List<Person>>> listPersons(String spaceId) => _local(() async {
    final rows = await _store.rows(RowKind.person, spaceId: spaceId);
    return [for (final r in rows) Person.fromJson(r)]
      ..sort((a, b) => a.fullName.compareTo(b.fullName));
  });

  @override
  Future<Result<List<Relationship>>> listRelationships(String spaceId) =>
      _local(() async {
        final rows = await _store.rows(RowKind.relationship, spaceId: spaceId);
        return [for (final r in rows) Relationship.fromJson(r)];
      });

  @override
  Future<Result<Person>> createPerson(Person person) => _local(() async {
    final id = person.id.isEmpty ? newUuid() : person.id;
    return await _change(OpType.personCreate, {
      ...person.toRow(),
      'id': id,
      'created_by': userId,
    });
  });

  @override
  Future<Result<Person>> updatePerson(Person person) => _local(() async {
    final current = await _store.row(RowKind.person, person.id);
    if (current == null) throw const NotFoundFailure();
    return await _change(OpType.personUpdate, {...current, ...person.toRow()});
  });

  Future<Person> _change(OpType type, JsonMap row) async {
    await _store.change(
      OutboxOp(
        type: type,
        rowKind: RowKind.person,
        rowId: row['id'] as String,
        payload: row,
      ),
      spaceId: row['space_id'] as String,
      body: row,
    );
    unawaited(engine.sync());
    return Person.fromJson(row);
  }

  @override
  Future<Result<Relationship>> addRelationship({
    required String personId,
    required String relatedPersonId,
    required RelationshipType type,
  }) => _local(() async {
    final space = await _space();
    if (space == null) throw const NotFoundFailure();
    // The backend keeps one relationship per pair and type.
    for (final r in await _store.rows(RowKind.relationship)) {
      final have = Relationship.fromJson(r);
      if (have.personId == personId &&
          have.relatedPersonId == relatedPersonId &&
          have.type == type) {
        return have;
      }
    }
    final row = <String, dynamic>{
      'id': newUuid(),
      'space_id': space.id,
      'person_id': personId,
      'related_person_id': relatedPersonId,
      'type': type.name,
      'status': RelationshipStatus.pending.name,
      'created_by': userId,
    };
    await _changeRelationship(OpType.relationshipCreate, row);
    return Relationship.fromJson(row);
  });

  @override
  Future<Result<void>> confirmRelationship(String relationshipId) =>
      _local(() async {
        final current = await _store.row(RowKind.relationship, relationshipId);
        if (current == null) throw const NotFoundFailure();
        await _changeRelationship(OpType.relationshipConfirm, {
          ...current,
          'status': RelationshipStatus.confirmed.name,
        });
      });

  Future<void> _changeRelationship(OpType type, JsonMap row) async {
    await _store.change(
      OutboxOp(
        type: type,
        rowKind: RowKind.relationship,
        rowId: row['id'] as String,
        payload: row,
      ),
      spaceId: row['space_id'] as String,
      body: row,
    );
    unawaited(engine.sync());
  }

  // ---------- online only: these change who may see what ----------

  /// Runs an online action, then brings the phone in step before the screen
  /// reads again. A failed sync doesn't undo what the server already did.
  Future<Result<T>> _online<T>(Future<Result<T>> action) async {
    final result = await action;
    if (result is Success<T>) await engine.sync();
    return result;
  }

  @override
  Future<Result<FamilySpace>> createSpace(String name) =>
      _online(remote.createSpace(name));

  @override
  Future<Result<FamilySpace>> joinSpace(String inviteCode) =>
      _online(remote.joinSpace(inviteCode));

  @override
  Future<Result<FamilyPreview>> previewFamily(String inviteCode) =>
      remote.previewFamily(inviteCode);

  @override
  Future<Result<String>> rotateInviteCode(String spaceId) =>
      _online(remote.rotateInviteCode(spaceId));

  @override
  Future<Result<void>> removeMember(String membershipId) =>
      _online(remote.removeMember(membershipId));

  @override
  Future<Result<String>> setMyDisplayName(String name) =>
      _online(remote.setMyDisplayName(name));

  @override
  Future<Result<void>> deletePerson(String id) async {
    // Changes still queued for them go first: one sent afterwards would
    // bring the person back.
    final failure = await engine.sync();
    final waiting = await _store.pendingOps();
    if (waiting.any(
      (op) =>
          op.rowId == id ||
          op.payload['person_id'] == id ||
          op.payload['related_person_id'] == id,
    )) {
      return Failed(failure ?? const NetworkFailure());
    }
    final result = await remote.deletePerson(id);
    if (result is Success<void>) {
      await _store.deleteRow(RowKind.person, id);
      _store.announce({RowKind.person});
      await engine.sync();
    }
    return result;
  }

  /// Refused while something is still waiting to be sent: it would be lost.
  @override
  Future<Result<bool>> leaveSpace(String spaceId) async {
    await engine.sync();
    final jobs = await TransferStore(_store).all();
    if ((await _store.pendingOps()).isNotEmpty ||
        jobs.any((j) => j.stage != TransferStage.done)) {
      return const Failed(FamilyFailure(FamilyFailureReason.unsentChanges));
    }
    final result = await remote.leaveSpace(spaceId);
    // Gone from the phone even if this pull can't run.
    if (result is Success<bool> && await engine.sync() != null) {
      await _store.applyNoSpace();
    }
    return result;
  }

  /// Without a family there is no member row to read it from.
  @override
  Future<Result<String>> getMyDisplayName() async {
    final local = await _local(() async {
      for (final r in await _store.rows(RowKind.member)) {
        final m = FamilyMember.fromJson(r);
        if (m.userId == userId) return m.displayName;
      }
      return null;
    });
    return switch (local) {
      Success(value: final name?) => Success(name),
      Success() => await remote.getMyDisplayName(),
      Failed(:final failure) => Failed(failure),
    };
  }
}
