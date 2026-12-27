import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/family/data/family_repository.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/domain/invite_code.dart';
import 'package:family_stories/features/family/domain/remembrance.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Live backend implementation. Requires the migrations in supabase/migrations
/// to be deployed; access rules are enforced by RLS, not by this client.
class SupabaseFamilyRepository implements FamilyRepository {
  SupabaseFamilyRepository(this._client);
  final SupabaseClient _client;

  String get _uid => _client.auth.currentUser!.id;

  @override
  Future<Result<FamilySpace?>> getMySpace() => guard(_getMySpace);

  @override
  Future<Result<FamilySpace>> createSpace(String name) =>
      guard(() => _createSpace(name));

  @override
  Future<Result<FamilySpace>> joinSpace(String inviteCode) =>
      guard(() => _joinSpace(inviteCode));

  @override
  Future<Result<FamilyPreview>> previewFamily(String inviteCode) =>
      guard(() => _previewFamily(inviteCode));

  @override
  Future<Result<String>> rotateInviteCode(String spaceId) =>
      guard(() => _rotateInviteCode(spaceId));

  @override
  Future<Result<List<FamilyMember>>> listMembers(String spaceId) =>
      guard(() => _listMembers(spaceId));

  @override
  Future<Result<String>> getMyDisplayName() => guard(() async {
    final row = await _client
        .from('profiles')
        .select('display_name')
        .eq('id', _uid)
        .maybeSingle();
    return (row?['display_name'] as String?) ?? '';
  });

  @override
  Future<Result<String>> setMyDisplayName(String name) => guard(() async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > 40) {
      throw const FamilyException('invalid_display_name');
    }
    return await _client.rpc<String>(
      'set_my_display_name',
      params: {'p_name': trimmed},
    );
  });

  @override
  Future<Result<void>> removeMember(String membershipId) =>
      guard(() => _removeMember(membershipId));

  @override
  Future<Result<void>> deletePerson(String id) =>
      guard(() => _deletePerson(id));

  @override
  Future<Result<bool>> leaveSpace(String spaceId) => guard(
    () => _leaveSpace(spaceId),
    // As with deleting the account: once, and files take a while to remove.
    retries: 0,
    timeout: const Duration(seconds: 60),
  );

  @override
  Future<Result<List<Person>>> listPersons(String spaceId) =>
      guard(() => _listPersons(spaceId));

  @override
  Future<Result<Person>> createPerson(Person person) =>
      guard(() => _createPerson(person));

  @override
  Future<Result<Person>> updatePerson(Person person) =>
      guard(() => _updatePerson(person));

  @override
  Future<Result<List<Relationship>>> listRelationships(String spaceId) =>
      guard(() => _listRelationships(spaceId));

  @override
  Future<Result<Relationship>> addRelationship({
    required String personId,
    required String relatedPersonId,
    required RelationshipType type,
  }) => guard(
    () => _addRelationship(
      personId: personId,
      relatedPersonId: relatedPersonId,
      type: type,
    ),
  );

  @override
  Future<Result<void>> confirmRelationship(String relationshipId) =>
      guard(() => _confirmRelationship(relationshipId));

  Future<FamilySpace?> _getMySpace() async {
    final rows = await _client
        .from('family_memberships')
        .select('family_spaces(id, name, invite_code, invite_short_code)')
        .eq('user_id', _uid)
        .limit(1);
    if ((rows as List).isEmpty) return null;
    return FamilySpace.fromJson(
      Map<String, dynamic>.from(rows[0]['family_spaces'] as Map),
    );
  }

  Future<FamilySpace> _createSpace(String name) async {
    // One RPC creates the space and the caller's owner membership together:
    // RLS hides a space from anyone who isn't a member yet, and members
    // can't add themselves (migration 0007).
    final id = await _client.rpc<String>(
      'create_family_space',
      params: {'p_name': name},
    );
    final row = await _client
        .from('family_spaces')
        .select()
        .eq('id', id)
        .single();
    return FamilySpace.fromJson(row);
  }

  Future<FamilySpace> _joinSpace(String inviteCode) async {
    final code = InviteCode.parse(inviteCode);
    if (code == null) {
      throw const FamilyFailure(FamilyFailureReason.invalidInviteCode);
    }
    final id = switch (code) {
      UuidInviteCode() => await _client.rpc<String>(
        'join_family_space',
        params: {'p_invite_code': code.value},
      ),
      ShortInviteCode() => await _client.rpc<String>(
        'join_family_space_by_code',
        params: {'p_code': code.value},
      ),
    };
    final row = await _client
        .from('family_spaces')
        .select()
        .eq('id', id)
        .single();
    return FamilySpace.fromJson(row);
  }

  Future<FamilyPreview> _previewFamily(String inviteCode) async {
    final code = InviteCode.parse(inviteCode);
    if (code is! ShortInviteCode) {
      throw const FamilyFailure(FamilyFailureReason.invalidInviteCode);
    }
    final rows = await _client.rpc<List<dynamic>>(
      'preview_family_by_code',
      params: {'p_code': code.value},
    );
    if (rows.isEmpty) {
      throw const FamilyFailure(FamilyFailureReason.invalidInviteCode);
    }
    final r = Map<String, dynamic>.from(rows.first as Map);
    return FamilyPreview(
      name: r['name'] as String,
      memberCount: (r['member_count'] as num).toInt(),
    );
  }

  Future<String> _rotateInviteCode(String spaceId) =>
      _client.rpc<String>('rotate_invite_code', params: {'p_space': spaceId});

  Future<List<FamilyMember>> _listMembers(String spaceId) async {
    final rows = await _client
        .from('family_memberships')
        .select(
          'id, user_id, role, person_id, joined_at, profiles(display_name)',
        )
        .eq('space_id', spaceId);
    return [
      for (final r in (rows as List).cast<Map<String, dynamic>>())
        FamilyMember(
          id: r['id'] as String,
          userId: r['user_id'] as String,
          displayName:
              (r['profiles'] as Map?)?['display_name'] as String? ?? '',
          role: r['role'] as String,
          personId: r['person_id'] as String?,
        ),
    ];
  }

  Future<void> _removeMember(String membershipId) async {
    // RPC, not a raw delete: it records a rejoin block so the removed member
    // cannot come back on the unchanged invite code (migration 0004).
    await _client.rpc<String>(
      'remove_family_member',
      params: {'p_membership_id': membershipId},
    );
  }

  Future<void> _deletePerson(String id) async {
    final deleted = await _client
        .from('persons')
        .delete()
        .eq('id', id)
        .select('id');
    if (deleted.isNotEmpty) return;
    // RLS answers "not allowed" with zero rows, like "already gone".
    final still = await _client.from('persons').select('id').eq('id', id);
    if (still.isNotEmpty) throw const UnauthorizedFailure();
  }

  Future<bool> _leaveSpace(String spaceId) async {
    final response = await _client.functions.invoke(
      'leave-family',
      body: {'space_id': spaceId},
    );
    if (response.status != 200) {
      throw ServerFailure('leave-family returned ${response.status}');
    }
    final data = response.data;
    return data is Map && data['family_deleted'] == true;
  }

  Future<List<Person>> _listPersons(String spaceId) async {
    final rows = await _client
        .from('persons')
        .select()
        .eq('space_id', spaceId)
        .order('full_name');
    return [
      for (final r in (rows as List).cast<Map<String, dynamic>>())
        Person.fromJson(Map<String, dynamic>.from(r as Map)),
    ];
  }

  Future<Person> _createPerson(Person person) async {
    final row = await _client
        .from('persons')
        .insert({
          'space_id': person.spaceId,
          'full_name': person.fullName,
          'approx_birth_date': person.approxBirthDate,
          'approx_death_date': person.approxDeathDate,
          'bio': person.bio,
          'gender': person.gender?.name,
          'birth_date': formatDateOnly(person.birthDate),
          'death_date': formatDateOnly(person.deathDate),
          'show_mercy_line': person.showMercyLine,
          'created_by': _uid,
        })
        .select()
        .single();
    return Person.fromJson(row);
  }

  Future<Person> _updatePerson(Person person) async {
    final row = await _client
        .from('persons')
        .update({
          'full_name': person.fullName,
          'approx_birth_date': person.approxBirthDate,
          'approx_death_date': person.approxDeathDate,
          'bio': person.bio,
          'gender': person.gender?.name,
          'birth_date': formatDateOnly(person.birthDate),
          'death_date': formatDateOnly(person.deathDate),
          'show_mercy_line': person.showMercyLine,
        })
        .eq('id', person.id)
        .select()
        .single();
    return Person.fromJson(row);
  }

  Future<List<Relationship>> _listRelationships(String spaceId) async {
    final rows = await _client
        .from('relationships')
        .select()
        .eq('space_id', spaceId);
    return [
      for (final r in (rows as List).cast<Map<String, dynamic>>())
        Relationship.fromJson(Map<String, dynamic>.from(r as Map)),
    ];
  }

  Future<Relationship> _addRelationship({
    required String personId,
    required String relatedPersonId,
    required RelationshipType type,
  }) async {
    final space = await _getMySpace();
    final row = await _client
        .from('relationships')
        .insert({
          'space_id': space!.id,
          'person_id': personId,
          'related_person_id': relatedPersonId,
          'type': type.name,
          'status': 'pending',
          'created_by': _uid,
        })
        .select()
        .single();
    return Relationship.fromJson(row);
  }

  Future<void> _confirmRelationship(String relationshipId) async {
    await _client
        .from('relationships')
        .update({'status': 'confirmed'})
        .eq('id', relationshipId);
  }
}
