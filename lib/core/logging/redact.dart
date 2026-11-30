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

String redact(String input) => input
    .replaceAll(_jwt, '<jwt>')
    .replaceAllMapped(_secretField, (m) => '${m[1]}***')
    .replaceAll(_sbKey, 'sb_***')
    .replaceAllMapped(_email, (m) => '${m[1]}***@${m[2]}');
