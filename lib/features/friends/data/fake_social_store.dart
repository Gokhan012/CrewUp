import 'dart:async';

import '../domain/friend_groups.dart';
import '../domain/friendship.dart';

/// In-memory friendships and blocks, shared by the fake friend and message
/// repositories (like the `friendships` / `blocks` tables of step 7e).
class FakeSocialStore {
  FakeSocialStore({DateTime Function()? clock, bool seed = true})
    : _now = clock ?? DateTime.now {
    if (seed) {
      graph = fakeSocialSeed(_now());
      _nextGroup = 2;
    }
  }

  final DateTime Function() _now;
  final _changes = StreamController<void>.broadcast();

  /// The current friendships and blocks.
  FriendGraph graph = const FriendGraph();
  int _nextGroup = 1;

  /// A new group id ("group-N").
  String nextGroupId() => 'group-${_nextGroup++}';

  DateTime now() => _now();

  /// Fires after every change.
  Stream<void> get changes => _changes.stream;

  /// Applies [change] and notifies; a [FriendFailure] leaves it unchanged.
  void update(FriendGraph Function(FriendGraph graph) change) {
    graph = change(graph);
    if (!_changes.isClosed) _changes.add(null);
  }

  void dispose() => _changes.close();
}

/// Deterministic demo relationships around the seeded users (ids of
/// fake_auth_seed.dart). Ece (user-1): friends with Mert and Selin, a
/// request from Berk, her own request to Can, suggestions through Mert and
/// Selin (Zeynep with two mutual friends; Elif and Emre with one), and a
/// group "Piknik ekibi" with Mert and Selin.
FriendGraph fakeSocialSeed(DateTime now) {
  Friendship accepted(String a, String b, int daysAgo) => Friendship(
    requesterId: a,
    addresseeId: b,
    status: FriendshipStatus.accepted,
    createdAt: now.subtract(Duration(days: daysAgo + 1)),
    respondedAt: now.subtract(Duration(days: daysAgo)),
  );
  Friendship pending(String from, String to, int hoursAgo) => Friendship(
    requesterId: from,
    addresseeId: to,
    status: FriendshipStatus.pending,
    createdAt: now.subtract(Duration(hours: hoursAgo)),
  );
  return FriendGraph(
    friendships: [
      accepted('user-1', 'user-2', 60),
      accepted('user-3', 'user-1', 45),
      accepted('user-2', 'user-3', 40),
      accepted('user-2', 'user-5', 30),
      accepted('user-5', 'user-3', 28),
      accepted('user-3', 'user-6', 20),
      accepted('user-7', 'user-2', 15),
      accepted('user-4', 'user-8', 12),
      accepted('user-4', 'user-9', 10),
      pending('user-4', 'user-1', 5),
      pending('user-1', 'user-8', 30),
      pending('user-10', 'user-2', 3),
    ],
    groups: const [
      FriendGroup(
        id: 'group-1',
        ownerId: 'user-1',
        name: 'Piknik ekibi',
        memberIds: ['user-2', 'user-3'],
      ),
    ],
  );
}
