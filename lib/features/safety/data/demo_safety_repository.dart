import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/safety/data/safety_repository.dart';

/// DEMO MODE ONLY. Reports go nowhere; hidden members are kept in memory.
class DemoSafetyRepository implements SafetyRepository {
  final _hidden = <String>{};

  @override
  Future<Result<void>> reportContent({
    required ReportTarget type,
    required String targetId,
    required ReportReason reason,
    String note = '',
  }) async => switch (cleanReportNote(note)) {
    Success() => const Success(null),
    Failed(:final failure) => Failed(failure),
  };

  @override
  Future<Result<Set<String>>> hiddenMembers() async => Success({..._hidden});

  @override
  Future<Result<void>> hideMember(String userId) async {
    _hidden.add(userId);
    return const Success(null);
  }

  @override
  Future<Result<void>> showMember(String userId) async {
    _hidden.remove(userId);
    return const Success(null);
  }
}
