final _jwt = RegExp(r'eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+');

final _secretField = RegExp(
  r'''(["']?\b(?:apikey|authorization|password|access_token|refresh_token)["']?\s*[:=]\s*)(?:Bearer\s+)?(?:"[^"]*"|'[^']*'|[^\s"',&;}\]]+)''',
  caseSensitive: false,
);

final _sbKey = RegExp(
  r'\bsb_(?:publishable|secret)_[A-Za-z0-9_-]+|\bsb_[A-Za-z0-9_-]{20,}',
);

final _email = RegExp(
  r'([A-Za-z0-9._%+-])[A-Za-z0-9._%+-]*@([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,})',
);

/// Masks secrets in a log line: JWTs, Supabase keys, values of apikey /
/// authorization / password / token fields, and e-mail local parts (first
/// character and domain are kept). Applied to every logged line.
String redact(String input) => input
    .replaceAll(_jwt, '<jwt>')
    .replaceAllMapped(_secretField, (m) => '${m[1]}***')
    .replaceAll(_sbKey, 'sb_***')
    .replaceAllMapped(_email, (m) => '${m[1]}***@${m[2]}');
