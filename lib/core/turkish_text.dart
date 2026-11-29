/// Initials of a name for avatars: first letter of the first and the last
/// word, kept exactly as written (no case conversion, so "ş" stays "ş").
String initialsOf(String fullName) {
  final words = fullName.trim().split(RegExp(r'\s+'));
  if (words.first.isEmpty) return '?';
  String first(String word) => String.fromCharCode(word.runes.first);
  if (words.length == 1) return first(words.first);
  return first(words.first) + first(words.last);
}

/// Turkish-aware lower case: "İ" → "i" and "I" → "ı" (plain toLowerCase
/// turns "I" into "i" and "İ" into "i̇").
String turkishLowerCase(String text) =>
    text.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

final _punctuation = RegExp(r'[^\p{L}\p{N}\s]', unicode: true);
final _spaces = RegExp(r'\s+');

/// Key for comparing titles: Turkish lower case, punctuation removed,
/// spaces trimmed and collapsed. "Mangal  Kömürü!" → "mangal kömürü".
String normalizeTitle(String title) =>
    turkishLowerCase(title)
        .replaceAll(_punctuation, '')
        .replaceAll(_spaces, ' ')
        .trim();

const _turkishAlphabet = 'abcçdefgğhıijklmnoöprsştuüvyz';

/// Compares names in Turkish alphabetical order ("Çağla" after "Ceren",
/// "Ilgın" before "İpek"), case-insensitively; ties fall back to the raw
/// strings so the order is total.
int compareTurkish(String a, String b) {
  final x = turkishLowerCase(a);
  final y = turkishLowerCase(b);
  final n = x.length < y.length ? x.length : y.length;
  for (var i = 0; i < n; i++) {
    if (x[i] == y[i]) continue;
    final xi = _turkishAlphabet.indexOf(x[i]);
    final yi = _turkishAlphabet.indexOf(y[i]);
    if (xi >= 0 && yi >= 0) return xi.compareTo(yi);
    return x[i].compareTo(y[i]);
  }
  final byLength = x.length.compareTo(y.length);
  return byLength != 0 ? byLength : a.compareTo(b);
}

const _transliteration = {
  'ç': 'c',
  'ğ': 'g',
  'ı': 'i',
  'ö': 'o',
  'ş': 's',
  'ü': 'u',
  'â': 'a',
  'î': 'i',
  'û': 'u',
};

/// ASCII file-name part: "Selin'in Doğum Günü" → "selinin-dogum-gunu".
/// Apostrophes vanish, other non-letters become single dashes.
String asciiSlug(String text, {String fallback = 'etkinlik'}) {
  final lower = turkishLowerCase(text).replaceAll(RegExp("['’]"), '');
  final buffer = StringBuffer();
  for (final char in lower.split('')) {
    buffer.write(_transliteration[char] ?? char);
  }
  final slug = buffer
      .toString()
      .replaceAll(RegExp('[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return slug.isEmpty ? fallback : slug;
}
