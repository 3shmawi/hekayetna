import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/safety/data/safety_repository.dart';
import 'package:family_stories/features/safety/data/terms.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Postgres "already there": only insert and select are granted, so doing
/// something twice is a success, not an update.
const _duplicate = '23505';

Future<void> _insertOnce(
  SupabaseClient client,
  String table,
  Map<String, Object> values,
) async {
  try {
    await client.from(table).insert(values);
  } on PostgrestException catch (error) {
    if (error.code != _duplicate) rethrow;
  }
}

class SupabaseSafetyRepository implements SafetyRepository {
  SupabaseSafetyRepository(this._client);
  final SupabaseClient _client;

  String get _uid => _client.auth.currentUser!.id;

  @override
  Future<Result<void>> reportContent({
    required ReportTarget type,
    required String targetId,
    required ReportReason reason,
    String note = '',
  }) {
    final cleaned = cleanReportNote(note);
    if (cleaned case Failed(:final failure)) {
      return Future.value(Failed(failure));
    }
    // The server ignores a repeat, so a retry can't report twice.
    return guard(() async {
      await _client.rpc<dynamic>(
        'report_content',
        params: {
          'p_type': type.name,
          'p_target': targetId,
          'p_reason': reason.wire,
          'p_note': (cleaned as Success<String?>).value,
        },
      );
    });
  }

  @override
  Future<Result<Set<String>>> hiddenMembers() => guard(() async {
    final rows = await _client.from('member_blocks').select('blocked_user_id');
    return {for (final r in rows) r['blocked_user_id'] as String};
  });

  @override
  Future<Result<void>> hideMember(String userId) => guard(
    () => _insertOnce(_client, 'member_blocks', {
      'user_id': _uid,
      'blocked_user_id': userId,
    }),
  );

  @override
  Future<Result<void>> showMember(String userId) => guard(() async {
    await _client
        .from('member_blocks')
        .delete()
        .eq('user_id', _uid)
        .eq('blocked_user_id', userId);
  });
}

class SupabaseTermsRemote implements TermsRemote {
  SupabaseTermsRemote(this._client);
  final SupabaseClient _client;

  @override
  Future<Result<void>> send(String userId, int version) => guard(
    () => _insertOnce(_client, 'terms_acceptances', {
      'user_id': userId,
      'version': version,
    }),
  );
}
