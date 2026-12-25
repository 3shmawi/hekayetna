import 'package:family_stories/core/backend/backend.dart';

/// This member's `push_tokens` rows (migration 0015). Throws on failure; the
/// service catches.
abstract interface class PushTokensRemote {
  /// Also moves the token from whoever used this phone before.
  Future<void> register({
    required String token,
    required String platform,
    required String locale,
    required bool showNames,
  });

  Future<void> unregister(String token);
}

class SupabasePushTokensRemote implements PushTokensRemote {
  const SupabasePushTokensRemote();

  @override
  Future<void> register({
    required String token,
    required String platform,
    required String locale,
    required bool showNames,
  }) => Backend.client.rpc<void>(
    'register_push_token',
    params: {
      'p_token': token,
      'p_platform': platform,
      'p_locale': locale,
      'p_show_names': showNames,
    },
  );

  @override
  Future<void> unregister(String token) => Backend.client.rpc<void>(
    'unregister_push_token',
    params: {'p_token': token},
  );
}
