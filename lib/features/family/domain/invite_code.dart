/// An invite code the app may send to the backend: either a 7-character
/// short code or an old UUID code. Anything else (hostile or junk input)
/// is rejected here, before any network call.
sealed class InviteCode {
  const InviteCode();

  /// Parses what a person typed, scanned or opened. Returns null for
  /// anything that is not a valid code.
  static InviteCode? parse(String? raw) {
    if (raw == null || raw.length > 64) return null;
    final trimmed = raw.trim();
    if (_uuid.hasMatch(trimmed)) return UuidInviteCode(trimmed.toLowerCase());
    final cleaned = trimmed.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
    if (cleaned.length == 7 && _short.hasMatch(cleaned)) {
      return ShortInviteCode(cleaned);
    }
    return null;
  }

  static final _uuid = RegExp(
    '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
    r'[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  /// The backend alphabet: no 0, O, 1, I or L.
  static final _short = RegExp(r'^[23456789ABCDEFGHJKMNPQRSTUVWXYZ]{7}$');

  /// What the backend and the links carry (no dash).
  String get value;
}

final class ShortInviteCode extends InviteCode {
  const ShortInviteCode(this.value);

  @override
  final String value;

  /// For people: `7K4-QM9`.
  String get display => '${value.substring(0, 3)}-${value.substring(3)}';
}

final class UuidInviteCode extends InviteCode {
  const UuidInviteCode(this.value);

  @override
  final String value;
}

/// The links a short code travels in, built here and nowhere else. The https
/// host comes from config (`LINK_HOST`, empty until the domain is verified),
/// never hard-coded.
abstract final class InviteLinks {
  static const scheme = 'familystories';

  static String deepLink(ShortInviteCode code) =>
      '$scheme://join/${code.value}';

  /// [host] when it can be a real, owned domain; null for nothing, a
  /// placeholder such as `example.com`, or anything that is not a bare host
  /// name (a scheme, a path, a port, `user@`).
  static String? verifiedHost(String? host) {
    final value = host?.trim().toLowerCase();
    if (value == null || value.length > 253 || !_host.hasMatch(value)) {
      return null;
    }
    final placeholder = RegExp(
      r'(^|\.)(example\.(com|org|net)|example|invalid|test|local|localhost)$',
    );
    return placeholder.hasMatch(value) ? null : value;
  }

  static final _host = RegExp(
    r'^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$',
  );

  static String? webLink(ShortInviteCode code, {required String? host}) {
    final verified = verifiedHost(host);
    return verified == null ? null : 'https://$verified/j/${code.value}';
  }

  /// The https link when a verified host is configured, the app's own scheme
  /// otherwise.
  static String link(ShortInviteCode code, {required String? host}) =>
      webLink(code, host: host) ?? deepLink(code);
}
