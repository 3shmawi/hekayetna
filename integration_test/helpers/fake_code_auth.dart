import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';

/// Stands in for the backend: any address gets a code, and 123456 signs in.
/// No mail is sent.
class FakeCodeAuth extends UnconfiguredAuthService {
  String? _email;

  @override
  Future<Result<void>> sendEmailCode(String email) async {
    _email = email;
    return const Success(null);
  }

  @override
  Future<Result<void>> verifyEmailCode(String email, String code) async {
    if (email != _email || code != '123456') {
      return const Failed(AuthFailure(AuthFailureReason.wrongCode));
    }
    Auth.user.value = AppUser(id: 'demo-user', email: email);
    return const Success(null);
  }
}
