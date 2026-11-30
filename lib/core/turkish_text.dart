String initialsOf(String fullName) {
  final words = fullName.trim().split(RegExp(r'\s+'));
  if (words.first.isEmpty) return '?';
  String first(String word) => String.fromCharCode(word.runes.first);
  if (words.length == 1) return first(words.first);
  return first(words.first) + first(words.last);
}

String turkishLowerCase(String text) =>
    text.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

final _punctuation = RegExp(r'[^\p{L}\p{N}\s]', unicode: true);
final _spaces = RegExp(r'\s+');

String normalizeTitle(String title) =>
    turkishLowerCase(title)
        .replaceAll(_punctuation, '')
        .replaceAll(_spaces, ' ')
        .trim();

const _turkishAlphabet = 'abcçdefgğhıijklmnoöprsştuüvyz';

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
