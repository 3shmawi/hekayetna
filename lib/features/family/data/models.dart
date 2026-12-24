import 'package:family_stories/features/family/domain/remembrance.dart';

/// Family domain models. Account (user), Person, and Story are separate
/// concepts: a person exists in the family network without any account.
class FamilySpace {
  const FamilySpace({
    required this.id,
    required this.name,
    required this.inviteCode,
    this.inviteShortCode = '',
  });

  factory FamilySpace.fromJson(Map<String, dynamic> j) => FamilySpace(
    id: j['id'] as String,
    name: j['name'] as String,
    inviteCode: j['invite_code'] as String? ?? '',
    inviteShortCode: j['invite_short_code'] as String? ?? '',
  );
  final String id;
  final String name;
  final String inviteCode;

  /// 7 characters, shown as `7K4-QM9` and carried in invite links.
  final String inviteShortCode;

  FamilySpace withShortCode(String code) => FamilySpace(
    id: id,
    name: name,
    inviteCode: inviteCode,
    inviteShortCode: code,
  );
}

/// What the join screen may show before someone joins.
class FamilyPreview {
  const FamilyPreview({required this.name, required this.memberCount});
  final String name;
  final int memberCount;
}

class FamilyMember {
  const FamilyMember({
    required this.id,
    required this.userId,
    required this.displayName,
    required this.role,
    this.personId,
    this.joinedAt,
  });

  /// A `family_memberships` row with its profile joined in.
  factory FamilyMember.fromJson(Map<String, dynamic> j) => FamilyMember(
    id: j['id'] as String,
    userId: j['user_id'] as String,
    displayName: (j['profiles'] as Map?)?['display_name'] as String? ?? '',
    role: j['role'] as String,
    personId: j['person_id'] as String?,
    joinedAt: DateTime.tryParse(j['joined_at'] as String? ?? ''),
  );
  final String id;
  final String userId;
  final String displayName;
  final String role; // 'owner' | 'member'
  final String? personId;

  /// When they joined the family; null when unknown.
  final DateTime? joinedAt;

  bool get isOwner => role == 'owner';
}

/// Optional, only used to say grandmother or grandfather.
enum PersonGender { female, male }

class Person {
  const Person({
    required this.id,
    required this.spaceId,
    required this.fullName,
    required this.createdBy,
    this.photoPath,
    this.approxBirthDate,
    this.approxDeathDate,
    this.bio,
    this.linkedUserId,
    this.gender,
    this.birthDate,
    this.deathDate,
    this.showMercyLine = true,
  });

  factory Person.fromJson(Map<String, dynamic> j) => Person(
    id: j['id'] as String,
    spaceId: j['space_id'] as String,
    fullName: j['full_name'] as String,
    photoPath: j['photo_path'] as String?,
    approxBirthDate: j['approx_birth_date'] as String?,
    approxDeathDate: j['approx_death_date'] as String?,
    bio: j['bio'] as String?,
    linkedUserId: j['linked_user_id'] as String?,
    createdBy: j['created_by'] as String,
    gender: switch (j['gender']) {
      'female' => PersonGender.female,
      'male' => PersonGender.male,
      _ => null,
    },
    birthDate: parseDateOnly(j['birth_date'] as String?),
    deathDate: parseDateOnly(j['death_date'] as String?),
    showMercyLine: j['show_mercy_line'] as bool? ?? true,
  );

  /// The shape the backend sends, so [Person.fromJson] reads it back.
  Map<String, dynamic> toRow() => {
    'id': id,
    'space_id': spaceId,
    'full_name': fullName,
    'photo_path': photoPath,
    'approx_birth_date': approxBirthDate,
    'approx_death_date': approxDeathDate,
    'bio': bio,
    'linked_user_id': linkedUserId,
    'created_by': createdBy,
    'gender': gender?.name,
    'birth_date': formatDateOnly(birthDate),
    'death_date': formatDateOnly(deathDate),
    'show_mercy_line': showMercyLine,
  };
  final String id;
  final String spaceId;
  final String fullName;
  final String? photoPath;
  final String? approxBirthDate;
  final String? approxDeathDate;
  final String? bio;
  final String? linkedUserId;
  final String createdBy;
  final PersonGender? gender;

  /// Exact days (date-only, see domain/remembrance.dart); the `approx`
  /// texts above stay for "about 2019".
  final DateTime? birthDate;
  final DateTime? deathDate;

  /// Whether their remembrance page says "الله يرحمه" in Arabic.
  final bool showMercyLine;
}

enum RelationshipType { parent, child, spouse, sibling }

enum RelationshipStatus { pending, confirmed }

class Relationship {
  const Relationship({
    required this.id,
    required this.personId,
    required this.relatedPersonId,
    required this.type,
    required this.status,
  });

  factory Relationship.fromJson(Map<String, dynamic> j) => Relationship(
    id: j['id'] as String,
    personId: j['person_id'] as String,
    relatedPersonId: j['related_person_id'] as String,
    type: RelationshipType.values.byName(j['type'] as String),
    status: RelationshipStatus.values.byName(j['status'] as String),
  );
  final String id;
  final String personId;
  final String relatedPersonId;
  final RelationshipType type;
  final RelationshipStatus status;
}
