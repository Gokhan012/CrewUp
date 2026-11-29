import '../../../core/turkish_text.dart';

const maxRecentSearches = 8;

/// [query] on top of [recents]: trimmed, case-insensitive duplicates
/// removed (Turkish-aware), at most [maxRecentSearches]. Blank queries
/// change nothing.
List<String> addRecentSearch(List<String> recents, String query) {
  final text = query.trim();
  if (text.isEmpty) return recents;
  final key = turkishLowerCase(text);
  return [
    text,
    ...recents.where((r) => turkishLowerCase(r) != key),
  ].take(maxRecentSearches).toList();
}

List<String> removeRecentSearch(List<String> recents, String query) =>
    recents.where((r) => r != query).toList();
