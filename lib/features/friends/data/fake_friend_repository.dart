import 'dart:async';

import '../../../core/watch_changes.dart';
import '../../auth/data/fake_user_store.dart';
import '../../auth/domain/app_user.dart';
import '../../events/data/fake_event_repository.dart';
import '../../events/domain/event.dart';
import '../domain/friend.dart';
import '../domain/friend_groups.dart';
import '../domain/friendship.dart';
import 'fake_social_store.dart';
import 'friend_repository.dart';

/// In-memory [FriendRepository] over [social] (friendships, blocks), the
/// fake [events] (shared events, invites) and [users] (names). All rules
/// live in [FriendGraph]; this class only applies them.
class FakeFriendRepository implements FriendRepository {
  FakeFriendRepository({
    required this.social,
    required this.events,
    required this.users,
    this.delay = const Duration(milliseconds: 250),
  });

  final FakeSocialStore social;
  final FakeEventRepository events;
  final FakeUserStore users;

  /// Artificial latency on every call, so loading states are visible.
  final Duration delay;

  static PublicProfile _public(AppUser u) =>
      PublicProfile(id: u.id, fullName: u.fullName, avatarUrl: u.avatarUrl);

  PublicProfile? _profile(String id) {
    final user = users.byId(id);
    return user == null ? null : _public(user);
  }

  Iterable<PublicProfile> get _people => users.users.map(_public);

  /// My event ids, in my event list order.
  List<String> _myEventIds(String userId) => events.memberEventIds(userId);

  /// Number of events [userId] shares with each other user.
  Map<String, int> _sharedEventCounts(String userId) {
    final counts = <String, int>{};
    for (final eventId in _myEventIds(userId)) {
      for (final m in events.membersOf(eventId)) {
        if (m.userId != userId) counts[m.userId] = (counts[m.userId] ?? 0) + 1;
      }
    }
    return counts;
  }

  /// Title of the most recent event [userId] shares with each other user.
  Map<String, String> _lastSharedTitles(String userId) {
    final byUser = <String, List<Event>>{};
    for (final id in _myEventIds(userId)) {
      final event = events.findEvent(id);
      if (event == null) continue;
      for (final m in events.membersOf(id)) {
        if (m.userId != userId) (byUser[m.userId] ??= []).add(event);
      }
    }
    return {
      for (final entry in byUser.entries)
        entry.key: latestEvent(entry.value)!.title,
    };
  }

  FriendsOverview _overview(String userId) {
    final graph = social.graph;
    final myEvents = _myEventIds(userId);
    final lastTitles = _lastSharedTitles(userId);
    List<String> shared(String other) => [
      for (final id in myEvents)
        if (events.membersOf(id).any((m) => m.userId == other)) id,
    ];
    FriendRequest request(Friendship f, String other) =>
        FriendRequest(profile: _profile(other)!, sentAt: f.createdAt);
    return FriendsOverview(
      friends: sortFriends([
        for (final p in profilesByName(graph.friendsOf(userId), _profile))
          Friend(
            profile: p,
            sharedEventIds: shared(p.id),
            mutualFriends: profilesByName(
              graph.mutualFriends(userId, p.id),
              _profile,
            ),
            favorite: graph.isFavorite(userId, p.id),
            lastSharedEventTitle: lastTitles[p.id],
          ),
      ]),
      groups: graph.groupsOf(userId),
      blocked: [
        for (final b in graph.blockedBy(userId))
          if (_profile(b.blockedId) case final p?)
            BlockedUser(profile: p, since: b.createdAt),
      ],
      hiddenSuggestions: graph.hiddenOf(userId).length,
      incoming: [
        for (final f in graph.incoming(userId))
          if (_profile(f.requesterId) != null) request(f, f.requesterId),
      ]..sort((a, b) => b.sentAt.compareTo(a.sentAt)),
      outgoing: [
        for (final f in graph.outgoing(userId))
          if (_profile(f.addresseeId) != null) request(f, f.addresseeId),
      ]..sort((a, b) => b.sentAt.compareTo(a.sentAt)),
      suggestions: rankSuggestions(
        me: userId,
        people: _people,
        graph: graph,
        sharedEvents: _sharedEventCounts(userId),
        firstName: (id) => _profile(id)?.firstName,
        sharedEventTitles: lastTitles,
      ),
    );
  }

  @override
  Stream<FriendsOverview> watchOverview(String userId) => watchChanges(
    // Joining / leaving events changes shared events.
    [social.changes, events.changes],
    () => _overview(userId),
  );

  @override
  Future<List<UserMatch>> searchUsers(
    String query, {
    required String userId,
  }) async {
    await Future<void>.delayed(delay);
    return searchPeople(
      me: userId,
      query: query,
      people: _people,
      graph: social.graph,
    );
  }

  Future<void> _apply(FriendGraph Function(FriendGraph g) change) async {
    await Future<void>.delayed(delay);
    social.update(change);
  }

  @override
  Future<void> sendRequest(String toUserId, {required String userId}) async {
    if (users.byId(toUserId) == null) throw const UserNotFound();
    await _apply((g) => g.sendRequest(userId, toUserId, social.now()));
  }

  @override
  Future<void> cancelRequest(String toUserId, {required String userId}) =>
      _apply((g) => g.cancel(userId, toUserId));

  @override
  Future<void> acceptRequest(String fromUserId, {required String userId}) =>
      _apply((g) => g.accept(userId, fromUserId, social.now()));

  @override
  Future<void> declineRequest(String fromUserId, {required String userId}) =>
      _apply((g) => g.decline(userId, fromUserId));

  @override
  Future<void> unfriend(String friendId, {required String userId}) =>
      _apply((g) => g.unfriend(userId, friendId));

  @override
  Future<void> block(String otherId, {required String userId}) =>
      _apply((g) => g.block(userId, otherId, social.now()));

  @override
  Future<void> inviteToEvent(
    String eventId,
    List<String> friendIds, {
    required String userId,
  }) async {
    await Future<void>.delayed(delay);
    final event = events.findEvent(eventId);
    if (event == null || !event.isOwnedBy(userId)) {
      throw const NotEventOwnerToInvite();
    }
    if (event.isFinished(social.now())) throw const EventFinishedForInvite();
    final members = {for (final m in events.membersOf(eventId)) m.userId};
    for (final id in friendIds) {
      if (!social.graph.areFriends(userId, id)) throw const NotFriends();
      if (members.contains(id)) throw const AlreadyEventMember();
    }
    for (final id in friendIds) {
      events.addInvitedMember(eventId, id);
    }
  }

  @override
  Future<List<Event>> invitableEvents(
    String friendId, {
    required String userId,
  }) async {
    await Future<void>.delayed(delay);
    return [
      for (final id in _myEventIds(userId))
        if (events.findEvent(id) case final event?
            when canInviteFriend(
              event: event,
              me: userId,
              friendId: friendId,
              memberIds: events.membersOf(id).map((m) => m.userId),
              now: social.now(),
            ))
          event,
    ];
  }

  @override
  Future<void> toggleFavorite(String friendId, {required String userId}) =>
      _apply((g) => g.toggleFavorite(userId, friendId));

  @override
  Future<FriendGroup> createGroup(
    String name,
    List<String> memberIds, {
    required String userId,
  }) async {
    final id = social.nextGroupId();
    await _apply((g) => g.createGroup(userId, id, name, memberIds));
    return social.graph.groups.firstWhere((g) => g.id == id);
  }

  @override
  Future<void> renameGroup(
    String groupId,
    String name, {
    required String userId,
  }) => _apply((g) => g.renameGroup(userId, groupId, name));

  @override
  Future<void> setGroupMembers(
    String groupId,
    List<String> memberIds, {
    required String userId,
  }) => _apply((g) => g.setGroupMembers(userId, groupId, memberIds));

  @override
  Future<void> deleteGroup(String groupId, {required String userId}) =>
      _apply((g) => g.deleteGroup(userId, groupId));

  @override
  Future<void> hideSuggestion(String otherId, {required String userId}) =>
      _apply((g) => g.hideSuggestion(userId, otherId));

  @override
  Future<void> restoreSuggestions({required String userId}) =>
      _apply((g) => g.restoreSuggestions(userId));

  @override
  Future<void> unblock(String otherId, {required String userId}) =>
      _apply((g) => g.unblock(userId, otherId));

  @override
  Future<String> friendCode({required String userId}) async {
    await Future<void>.delayed(delay);
    return FriendCode.forUser(userId);
  }

  @override
  Future<PublicProfile> sendRequestByCode(
    String code, {
    required String userId,
  }) async {
    final normalized = FriendCode.normalize(code);
    if (normalized == null) throw const InvalidFriendCode();
    final owner = users.users
        .where((u) => FriendCode.forUser(u.id) == normalized)
        .firstOrNull;
    if (owner == null) throw const FriendCodeNotFound();
    if (owner.id == userId) throw const OwnFriendCode();
    if (social.graph.areFriends(userId, owner.id)) throw const AlreadyFriends();
    if (social.graph.isBlocked(userId, owner.id)) throw const FriendBlocked();
    await _apply((g) => g.sendRequest(userId, owner.id, social.now()));
    return _public(owner);
  }
}
