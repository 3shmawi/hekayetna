import 'package:family_stories/core/network/app_failure.dart';
import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';

/// Maps Supabase errors to an [AppFailure]; `null` for anything else.
AppFailure? backendFailure(Object error) => switch (error) {
  // http's ClientException wraps "Failed host lookup" (no connection).
  ClientException() => NetworkFailure(error),
  AuthWeakPasswordException() => AuthFailure(
    AuthFailureReason.weakPassword,
    error,
  ),
  AuthException(code: 'invalid_credentials') => AuthFailure(
    AuthFailureReason.invalidCredentials,
    error,
  ),
  AuthException(code: 'user_already_exists' || 'email_exists') => AuthFailure(
    AuthFailureReason.emailInUse,
    error,
  ),
  AuthException(code: 'email_not_confirmed') => AuthFailure(
    AuthFailureReason.emailNotConfirmed,
    error,
  ),
  AuthException(code: 'otp_expired') => AuthFailure(
    AuthFailureReason.wrongCode,
    error,
  ),
  AuthException(
    code: 'over_email_send_rate_limit' || 'over_request_rate_limit',
  ) =>
    AuthFailure(AuthFailureReason.tooManyRequests, error),
  AuthException(statusCode: '429') => AuthFailure(
    AuthFailureReason.tooManyRequests,
    error,
  ),
  // No answer from the server (offline, a gateway): not "not allowed".
  AuthRetryableFetchException() => NetworkFailure(error),
  AuthException(code: 'email_address_invalid' || 'validation_failed') =>
    AuthFailure(AuthFailureReason.invalidEmail, error),
  AuthException(code: 'reauthentication_needed' || 'same_password') =>
    AuthFailure(AuthFailureReason.recentLoginRequired, error),
  FunctionException(status: 401 || 403) => UnauthorizedFailure(error),
  FunctionException() => ServerFailure(error),
  AuthException() => UnauthorizedFailure(error),
  StorageException() => _storageFailure(error),
  PostgrestException(:final message) when _familyReason(message) != null =>
    FamilyFailure(_familyReason(message)!, error),
  PostgrestException(code: 'PGRST116') => NotFoundFailure(error),
  PostgrestException(code: '42501') => UnauthorizedFailure(error),
  PostgrestException(:final String code) when code.startsWith('22') =>
    ValidationFailure(error),
  PostgrestException() => ServerFailure(error),
  _ => null,
};

FamilyFailureReason? _familyReason(String message) => switch (message) {
  'invalid_invite_code' => FamilyFailureReason.invalidInviteCode,
  'member_removed' => FamilyFailureReason.memberRemoved,
  'not_owner' => FamilyFailureReason.notOwner,
  'cannot_remove_self' => FamilyFailureReason.cannotRemoveSelf,
  'membership_not_found' => FamilyFailureReason.membershipNotFound,
  _ => null,
};

/// Storage answers carry an HTTP status (a number or a string, or none).
AppFailure _storageFailure(StorageException error) {
  final status = int.tryParse(error.statusCode ?? '');
  return switch (status) {
    413 => AudioFileFailure(AudioFileFailureReason.tooLarge, error),
    409 => ConflictFailure(error),
    400 || 401 || 403 => UnauthorizedFailure(error),
    404 => NotFoundFailure(error),
    final int s when s >= 500 && s < 600 => ServerFailure(error),
    _ => UnknownFailure(error),
  };
}

/// The backend was down for a moment: a gateway or server that answered
/// 502/503/504 (see `isOutage`). No connection and timeouts are caught by
/// `isOutage` itself.
bool backendOutage(Object error) => switch (error) {
  PostgrestException(:final code) => _down.contains(code),
  StorageException(:final statusCode) => _down.contains(statusCode),
  FunctionException(:final status) => _down.contains('$status'),
  AuthRetryableFetchException() => true,
  _ => false,
};

/// The database refused the data itself (a missing parent row, a broken
/// rule): sending the same thing again can't work.
bool backendRefusedData(Object? error) =>
    error is PostgrestException && (error.code?.startsWith('23') ?? false);

/// The status or database code of a backend error, never its message. For
/// crash reports.
String? backendErrorCode(Object error) => switch (error) {
  PostgrestException(:final code) => code,
  StorageException(:final statusCode) => statusCode,
  AuthException(:final code) => code,
  FunctionException(:final status) => '$status',
  _ => null,
};

const _down = {'502', '503', '504'};
