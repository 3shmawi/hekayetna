import 'package:family_stories/features/family/domain/invite_code.dart';

/// Pasted text longer than this is not an invitation.
const inviteTextMaxLength = 2000;

/// The one invite code in [raw]: a typed code, a link, or a whole message
/// containing either (in English or Arabic). Null when there is none, when
/// there are several different ones, or when the text is too long.
///
/// Inside a longer text a bare code must look like one: written in capitals
/// (as the app shows it) or containing a digit, without spaces inside. Words
/// such as "grandma" are made of the same letters as a code.
InviteCode? extractInviteCode(String? raw) {
  if (raw == null || raw.length > inviteTextMaxLength) return null;
  final text = raw
      // Direction marks chat apps add, and fancy dashes.
      .replaceAll(RegExp('[\u200b-\u200f\u061c\u202a-\u202e\u2066-\u2069]'), '')
      .replaceAll(RegExp('[\u2010-\u2015\u2212]'), '-')
      .replaceAllMapped(RegExp('[\u0660-\u0669\u06f0-\u06f9]'), (m) {
        final unit = m[0]!.codeUnitAt(0);
        return '${unit - (unit >= 0x06f0 ? 0x06f0 : 0x0660)}';
      })
      .trim();

  // The whole text is a code, as typed: any case, spaces or a dash.
  final typed = InviteCode.parse(text);
  if (typed != null) return typed;

  final found = <String, InviteCode>{};
  void add(String candidate) {
    final code = InviteCode.parse(candidate);
    if (code != null) found[code.value] = code;
  }

  // Links first; then every link leaves the text, so that a host or a path
  // is never read as a code.
  final links = RegExp(
    r'(?:familystories://|https?://[^\s/]+/)(?:join|j)/([0-9A-Za-z-]+)',
    caseSensitive: false,
  );
  for (final m in links.allMatches(text)) {
    add(m[1]!);
  }
  final rest = text.replaceAll(RegExp(r'[A-Za-z][A-Za-z0-9+.-]*://\S*'), ' ');

  final uuids = RegExp(
    '(?<![0-9A-Za-z-])[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}'
    '(?![0-9A-Za-z-])',
  );
  for (final m in uuids.allMatches(rest)) {
    add(m[0]!);
  }
  final bare = RegExp(
    '(?<![0-9A-Za-z_@.-])[0-9A-Za-z]{3}-?[0-9A-Za-z]{4}(?![0-9A-Za-z_@-])',
  );
  for (final m in bare.allMatches(rest.replaceAll(uuids, ' '))) {
    final token = m[0]!;
    if (token == token.toUpperCase() || token.contains(RegExp('[0-9]'))) {
      add(token);
    }
  }
  return found.length == 1 ? found.values.single : null;
}
