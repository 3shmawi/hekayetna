import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('maps Supabase errors', () {
    expect(
      AppFailure.from(const AuthException('expired')),
      isA<UnauthorizedFailure>(),
    );
    expect(
      AppFailure.from(const PostgrestException(message: 'x', code: 'PGRST116')),
      isA<NotFoundFailure>(),
    );
    expect(
      AppFailure.from(const PostgrestException(message: 'x', code: '42501')),
      isA<UnauthorizedFailure>(),
    );
    expect(
      AppFailure.from(const PostgrestException(message: 'x', code: '22P02')),
      isA<ValidationFailure>(),
    );
    expect(
      AppFailure.from(const PostgrestException(message: 'x', code: '500')),
      isA<ServerFailure>(),
    );
  });

  test('an expired session is not retried', () async {
    var calls = 0;
    final result = await guard<void>(() async {
      calls++;
      throw const AuthException('expired');
    }, delay: Duration.zero);

    expect(calls, 1);
    expect((result as Failed<void>).failure, isA<UnauthorizedFailure>());
  });

  test('maps storage errors by status code', () {
    AppFailure f(String? code) =>
        AppFailure.from(StorageException('x', statusCode: code));
    expect(
      f('413'),
      isA<AudioFileFailure>().having(
        (a) => a.reason,
        'reason',
        AudioFileFailureReason.tooLarge,
      ),
    );
    expect(f('409'), isA<ConflictFailure>());
    expect(f('400'), isA<UnauthorizedFailure>());
    expect(f('401'), isA<UnauthorizedFailure>());
    expect(f('403'), isA<UnauthorizedFailure>());
    expect(f('404'), isA<NotFoundFailure>());
    expect(f('500'), isA<ServerFailure>());
    expect(f('503'), isA<ServerFailure>());
    expect(f('418'), isA<UnknownFailure>());
    expect(f('oops'), isA<UnknownFailure>());
    expect(f(null), isA<UnknownFailure>());
  });
}
