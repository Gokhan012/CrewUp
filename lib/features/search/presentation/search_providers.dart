import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../domain/recent_searches.dart';

/// Wait after the last keystroke before searching; tests use zero.
final searchDebounceProvider = Provider<Duration>(
  (ref) => const Duration(milliseconds: 250),
);

/// Recent searches per user id, in memory (lost on restart, like the
/// other fakes).
final recentSearchesStoreProvider =
    NotifierProvider<RecentSearchesStore, Map<String, List<String>>>(
      RecentSearchesStore.new,
    );

class RecentSearchesStore extends Notifier<Map<String, List<String>>> {
  @override
  Map<String, List<String>> build() => const {};

  void add(String userId, String query) => state = {
    ...state,
    userId: addRecentSearch(state[userId] ?? const [], query),
  };

  void remove(String userId, String query) => state = {
    ...state,
    userId: removeRecentSearch(state[userId] ?? const [], query),
  };

  void clear(String userId) => state = {...state, userId: const []};
}

/// The current user's recent searches, newest first.
final recentSearchesProvider = Provider<List<String>>((ref) {
  final userId = ref.watch(currentUserProvider.select((user) => user?.id));
  if (userId == null) return const [];
  return ref.watch(recentSearchesStoreProvider)[userId] ?? const [];
});
