/// Removes personal and secret text before anything goes to crash reporting
/// (docs/security.md → "What monitoring sends"). Pure Dart, no Sentry types.
abstract final class Scrubber {
  static const text = '<text>';

  /// Longer input is cut first: nothing useful is that long, and it bounds
  /// the work a hostile string can cause.
  static const maxLength = 2000;

  static final _url = RegExp(r'\b([a-zA-Z][a-zA-Z0-9+.\-]{1,20})://[^\s"<>]*');
  static final _jwt = RegExp(
    r'\beyJ[A-Za-z0-9_\-]{5,}(?:\.[A-Za-z0-9_\-]*){1,4}',
  );
  static final _email = RegExp(r'[^\s@<>"]+@[^\s@<>"]+\.[^\s@<>",;:)]+');
  static final _uuid = RegExp(
    '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
    '[0-9a-fA-F]{4}-[0-9a-fA-F]{12}',
  );
  // `token=…`, `apikey: …`, `Bearer …` and the like, outside URLs.
  static final _secretPair = RegExp(
    r'\b(token|apikey|api_key|key|secret|password|authorization|signature|sig|'
    r'code)\b\s*[=:]\s*(?:bearer\s+)?\S+|\bbearer\s+\S+',
    caseSensitive: false,
  );
  // Anything with a slash between two names: absolute, relative and Windows
  // paths, including file names.
  static final _path = RegExp(
    r'(?:[A-Za-z]:)?(?:[^\s"<>]*[/\\])+[^\s"<>]*[^\s"<>.,;:)]',
  );
  static final _file = RegExp(
    r'[^\s"<>/\\]+\.(m4a|aac|wav|mp3|mp4|ogg|opus|jpe?g|png|heic|zip|json|db|'
    r'sqlite|part|pdf|txt)\b',
    caseSensitive: false,
  );
  static final _quoted = RegExp(
    '"[^"]*"|“[^”]*”|«[^»]*»|‘[^’]*’|`[^`]*`|'
    "(?<![A-Za-z])'[^']*'(?![A-Za-z])",
  );
  // A quote that never closes hides everything after it.
  static final _openQuote = RegExp(r'''["“«]|(?<![A-Za-z])['‘][^\s]''');
  static final _inviteCode = RegExp(
    r'\b[2-9A-HJKMNP-Z]{3}[- ]?[2-9A-HJKMNP-Z]{4}\b|'
    r'\b[2-9A-HJKMNP-Z]{3}-[2-9A-HJKMNP-Z]{3}\b',
  );
  // Arabic letters and presentation forms, with the spaces between words.
  static final _arabic = RegExp(
    r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]'
    r'(?:[\s\u200c-\u200f]*'
    r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF])*',
  );
  static final _longToken = RegExp(
    r'\b(?=[A-Za-z0-9_\-]*\d)[A-Za-z0-9_\-]{24,}\b',
  );

  static String scrub(String input) {
    var out = input.length > maxLength ? input.substring(0, maxLength) : input;
    out = out
        // Only the scheme stays: hosts, paths and query strings can name
        // the project, a person's file or carry a token.
        .replaceAllMapped(_url, (m) => '${m[1]}://<url>')
        .replaceAll(_jwt, '<token>')
        .replaceAll(_email, '<email>')
        .replaceAll(_uuid, '<id>')
        .replaceAll(_secretPair, '<secret>')
        .replaceAll(_quoted, text);
    final open = _openQuote.firstMatch(out);
    if (open != null) out = '${out.substring(0, open.start)}$text';
    return out
        .replaceAllMapped(
          _path,
          (m) => m[0]!.endsWith('://<url>') ? m[0]! : '<path>',
        )
        .replaceAll(_file, '<path>')
        .replaceAll(_inviteCode, '<code>')
        .replaceAll(_arabic, text)
        .replaceAll(_longToken, '<token>');
  }
}
