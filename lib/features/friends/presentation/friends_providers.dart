import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../../events/presentation/events_providers.dart';
import '../data/fake_friend_repository.dart';
import '../data/fake_social_store.dart';
import '../data/friend_repository.dart';
import '../domain/friend.dart';

final fakeSocialStoreProvider = Provider<FakeSocialStore>((ref) {
  final store = FakeSocialStore(
    clock: ref.watch(fakeEventRepositoryProvider).now,
  );
  ref.onDispose(store.dispose);
  return store;
});

final friendRepositoryProvider = Provider<FriendRepository>(
  (ref) => FakeFriendRepository(
    social: ref.watch(fakeSocialStoreProvider),
    events: ref.watch(fakeEventRepositoryProvider),
    users: ref.watch(fakeUserStoreProvider),
  ),
);

final friendsOverviewProvider = StreamProvider.autoDispose<FriendsOverview>((
  ref,
) {
  final userId = ref.watch(currentUserProvider.select((u) => u?.id));
  if (userId == null) return Stream.value(const FriendsOverview());
  return ref.watch(friendRepositoryProvider).watchOverview(userId);
});

final friendsBadgeProvider = Provider.autoDispose<int>((ref) {
  return ref.watch(friendsOverviewProvider).value?.incoming.length ?? 0;
});

final myFriendCodeProvider = FutureProvider.autoDispose<String>((ref) {
  final userId = ref.watch(currentUserProvider.select((u) => u?.id));
  if (userId == null) return Future.value('');
  return ref.watch(friendRepositoryProvider).friendCode(userId: userId);
});
