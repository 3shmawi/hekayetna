import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';

/// What can be reported; the name is the wire value.
enum ReportTarget { story, photo, person, member }

enum ReportReason {
  harmful('harmful'),
  privacy('privacy'),
  harassment('harassment'),
  sexual('sexual'),
  childSafety('child_safety'),
  other('other');

  const ReportReason(this.wire);

  final String wire;
}

/// Reporting and hiding (spec 19). Both need the server.
abstract class SafetyRepository {
  /// The server's limit for a report's note, in characters.
  static const noteMax = 500;

  Future<Result<void>> reportContent({
    required ReportTarget type,
    required String targetId,
    required ReportReason reason,
    String note = '',
  });

  /// The user ids of the members I hid.
  Future<Result<Set<String>>> hiddenMembers();

  Future<Result<void>> hideMember(String userId);

  Future<Result<void>> showMember(String userId);
}

/// The note as the server takes it; fails when it is too long.
Result<String?> cleanReportNote(String note) {
  final trimmed = note.trim();
  if (trimmed.runes.length > SafetyRepository.noteMax) {
    return const Failed(ValidationFailure());
  }
  return Success(trimmed.isEmpty ? null : trimmed);
}
