import '../../../core/domain_failure.dart';
import 'friend_groups.dart';

class PublicProfile {
  const PublicProfile({
    required this.id,
    required this.fullName,
    this.avatarUrl,
  });

  final String id;
  final String fullName;
  final String? avatarUrl;

  String get firstName => fullName.trim().split(RegExp(r'\s+')).first;

  @override
  bool operator ==(Object other) =>
      other is PublicProfile &&
      other.id == id &&
      other.fullName == fullName &&
      other.avatarUrl == avatarUrl;

  @override
  int get hashCode => Object.hash(id, fullName, avatarUrl);
}

enum FriendshipStatus { pending, accepted }

class Friendship {
  const Friendship({
    required this.requesterId,
    required this.addresseeId,
    required this.status,
    required this.createdAt,
    this.respondedAt,
  });

  final String requesterId;
  final String addresseeId;
  final FriendshipStatus status;
  final DateTime createdAt;

  final DateTime? respondedAt;

  bool involves(String userId) =>
      requesterId == userId || addresseeId == userId;

  bool isBetween(String a, String b) =>
      (requesterId == a && addresseeId == b) ||
      (requesterId == b && addresseeId == a);

  String otherThan(String userId) =>
      requesterId == userId ? addresseeId : requesterId;

  Friendship accept(DateTime at) => Friendship(
    requesterId: requesterId,
    addresseeId: addresseeId,
    status: FriendshipStatus.accepted,
    createdAt: createdAt,
    respondedAt: at,
  );
}

class Block {
  const Block({
    required this.blockerId,
    required this.blockedId,
    required this.createdAt,
  });

  final String blockerId;
  final String blockedId;
  final DateTime createdAt;
}

sealed class FriendFailure implements DomainFailure {
  const FriendFailure();
}

final class SelfFriendship extends FriendFailure {
  const SelfFriendship();
}

final class UserNotFound extends FriendFailure {
  const UserNotFound();
}

final class FriendshipExists extends FriendFailure {
  const FriendshipExists();
}

final class RequestNotFound extends FriendFailure {
  const RequestNotFound();
}

final class NotAddressee extends FriendFailure {
  const NotAddressee();
}

final class NotFriends extends FriendFailure {
  const NotFriends();
}

final class FriendBlocked extends FriendFailure {
  const FriendBlocked();
}

final class NotEventOwnerToInvite extends FriendFailure {
  const NotEventOwnerToInvite();
}

final class EventFinishedForInvite extends FriendFailure {
  const EventFinishedForInvite();
}

final class AlreadyEventMember extends FriendFailure {
  const AlreadyEventMember();
}

final class GroupNameInvalid extends FriendFailure {
  const GroupNameInvalid();
}

final class TooManyGroups extends FriendFailure {
  const TooManyGroups();
}

final class TooManyGroupMembers extends FriendFailure {
  const TooManyGroupMembers();
}

final class GroupMemberNotFriend extends FriendFailure {
  const GroupMemberNotFriend();
}

final class GroupNotFound extends FriendFailure {
  const GroupNotFound();
}

final class NotBlocked extends FriendFailure {
  const NotBlocked();
}

final class InvalidFriendCode extends FriendFailure {
  const InvalidFriendCode();
}

final class FriendCodeNotFound extends FriendFailure {
  const FriendCodeNotFound();
}

final class OwnFriendCode extends FriendFailure {
  const OwnFriendCode();
}

final class AlreadyFriends extends FriendFailure {
  const AlreadyFriends();
}

final class FriendNetworkFailure extends FriendFailure {
  const FriendNetworkFailure();
}

final class UnknownFriendFailure extends FriendFailure {
  const UnknownFriendFailure([this.cause]);

  final Object? cause;
}

class FriendGraph {
  const FriendGraph({
    this.friendships = const [],
    this.blocks = const [],
    this.favorites = const {},
    this.groups = const [],
    this.hidden = const {},
  });

  final List<Friendship> friendships;
  final List<Block> blocks;

  final Map<String, Set<String>> favorites;
  final List<FriendGroup> groups;

  final Map<String, Set<String>> hidden;

  Friendship? between(String a, String b) {
    for (final f in friendships) {
      if (f.isBetween(a, b)) return f;
    }
    return null;
  }

  bool isBlocked(String a, String b) => blocks.any(
    (x) =>
        (x.blockerId == a && x.blockedId == b) ||
        (x.blockerId == b && x.blockedId == a),
  );

  bool areFriends(String a, String b) =>
      between(a, b)?.status == FriendshipStatus.accepted;

  Set<String> friendsOf(String userId) => {
    for (final f in friendships)
      if (f.status == FriendshipStatus.accepted && f.involves(userId))
        f.otherThan(userId),
  };

  Set<String> mutualFriends(String a, String b) =>
      friendsOf(a).intersection(friendsOf(b));

  List<Friendship> incoming(String userId) => [
    for (final f in friendships)
      if (f.status == FriendshipStatus.pending && f.addresseeId == userId) f,
  ];

  List<Friendship> outgoing(String userId) => [
    for (final f in friendships)
      if (f.status == FriendshipStatus.pending && f.requesterId == userId) f,
  ];

  bool canMessage(String a, String b) => areFriends(a, b) && !isBlocked(a, b);

  FriendGraph _with(List<Friendship> friendships, [List<Block>? blocks]) =>
      _copy(friendships: friendships, blocks: blocks);

  FriendGraph _copy({
    List<Friendship>? friendships,
    List<Block>? blocks,
    Map<String, Set<String>>? favorites,
    List<FriendGroup>? groups,
    Map<String, Set<String>>? hidden,
  }) => FriendGraph(
    friendships: friendships ?? this.friendships,
    blocks: blocks ?? this.blocks,
    favorites: favorites ?? this.favorites,
    groups: groups ?? this.groups,
    hidden: hidden ?? this.hidden,
  );

  FriendGraph _unlinked(String a, String b) {
    Set<String> without(String owner, String other) => {
      for (final id in favorites[owner] ?? const <String>{})
        if (id != other) id,
    };
    return _copy(
      favorites: {...favorites, a: without(a, b), b: without(b, a)},
      groups: [
        for (final g in groups)
          if (g.ownerId == a || g.ownerId == b)
            g.copyWith(
              memberIds: [
                for (final id in g.memberIds)
                  if (id != (g.ownerId == a ? b : a)) id,
              ],
            )
          else
            g,
      ],
    );
  }

  bool isFavorite(String me, String other) =>
      favorites[me]?.contains(other) ?? false;

  FriendGraph toggleFavorite(String me, String friendId) {
    if (!areFriends(me, friendId)) throw const NotFriends();
    final mine = {...?favorites[me]};
    mine.contains(friendId) ? mine.remove(friendId) : mine.add(friendId);
    return _copy(favorites: {...favorites, me: mine});
  }

  List<FriendGroup> groupsOf(String me) => sortGroups([
    for (final g in groups)
      if (g.ownerId == me) g,
  ]);

  FriendGroup _ownGroup(String me, String groupId) {
    for (final g in groups) {
      if (g.id == groupId && g.ownerId == me) return g;
    }
    throw const GroupNotFound();
  }

  List<String> _validMembers(String me, List<String> memberIds) {
    final unique = <String>[
      for (final (i, id) in memberIds.indexed)
        if (memberIds.indexOf(id) == i) id,
    ];
    if (unique.any((id) => !areFriends(me, id))) {
      throw const GroupMemberNotFriend();
    }
    if (unique.length > FriendGroup.maxMembers) {
      throw const TooManyGroupMembers();
    }
    return unique;
  }

  FriendGraph createGroup(
    String me,
    String id,
    String name,
    List<String> memberIds,
  ) {
    final valid = FriendGroup.validName(name);
    if (valid == null) throw const GroupNameInvalid();
    if (groupsOf(me).length >= FriendGroup.maxGroups) {
      throw const TooManyGroups();
    }
    return _copy(
      groups: [
        ...groups,
        FriendGroup(
          id: id,
          ownerId: me,
          name: valid,
          memberIds: _validMembers(me, memberIds),
        ),
      ],
    );
  }

  FriendGraph renameGroup(String me, String groupId, String name) {
    final group = _ownGroup(me, groupId);
    final valid = FriendGroup.validName(name);
    if (valid == null) throw const GroupNameInvalid();
    return _replaceGroup(group, group.copyWith(name: valid));
  }

  FriendGraph setGroupMembers(String me, String groupId, List<String> ids) {
    final group = _ownGroup(me, groupId);
    return _replaceGroup(
      group,
      group.copyWith(memberIds: _validMembers(me, ids)),
    );
  }

  FriendGraph deleteGroup(String me, String groupId) {
    final group = _ownGroup(me, groupId);
    return _copy(
      groups: [
        for (final g in groups)
          if (g != group) g,
      ],
    );
  }

  FriendGraph _replaceGroup(FriendGroup old, FriendGroup updated) =>
      _copy(groups: [for (final g in groups) identical(g, old) ? updated : g]);

  Set<String> hiddenOf(String me) => hidden[me] ?? const {};

  FriendGraph hideSuggestion(String me, String other) => _copy(
    hidden: {
      ...hidden,
      me: {...hiddenOf(me), other},
    },
  );

  FriendGraph restoreSuggestions(String me) =>
      _copy(hidden: {...hidden, me: const {}});

  List<Block> blockedBy(String me) => [
    for (final b in blocks)
      if (b.blockerId == me) b,
  ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  FriendGraph unblock(String me, String other) {
    if (!blocks.any((b) => b.blockerId == me && b.blockedId == other)) {
      throw const NotBlocked();
    }
    return _copy(
      blocks: [
        for (final b in blocks)
          if (!(b.blockerId == me && b.blockedId == other)) b,
      ],
    );
  }

  FriendGraph sendRequest(String from, String to, DateTime at) {
    if (from == to) throw const SelfFriendship();
    if (isBlocked(from, to)) throw const FriendBlocked();
    if (between(from, to) != null) throw const FriendshipExists();
    return _with([
      ...friendships,
      Friendship(
        requesterId: from,
        addresseeId: to,
        status: FriendshipStatus.pending,
        createdAt: at,
      ),
    ]);
  }

  Friendship _pending(String a, String b) {
    final f = between(a, b);
    if (f == null || f.status != FriendshipStatus.pending) {
      throw const RequestNotFound();
    }
    return f;
  }

  FriendGraph accept(String me, String requesterId, DateTime at) {
    final f = _pending(me, requesterId);
    if (f.addresseeId != me) throw const NotAddressee();
    return _with([
      for (final x in friendships) identical(x, f) ? x.accept(at) : x,
    ]);
  }

  FriendGraph decline(String me, String requesterId) {
    final f = _pending(me, requesterId);
    if (f.addresseeId != me) throw const NotAddressee();
    return _with([...friendships]..remove(f));
  }

  FriendGraph cancel(String me, String addresseeId) {
    final f = _pending(me, addresseeId);
    if (f.requesterId != me) throw const NotAddressee();
    return _with([...friendships]..remove(f));
  }

  FriendGraph unfriend(String me, String other) {
    final f = between(me, other);
    if (f == null || f.status != FriendshipStatus.accepted) {
      throw const NotFriends();
    }
    return _with([...friendships]..remove(f))._unlinked(me, other);
  }

  FriendGraph block(String me, String other, DateTime at) {
    if (me == other) throw const SelfFriendship();
    final remaining = [
      for (final f in friendships)
        if (!f.isBetween(me, other)) f,
    ];
    final already = blocks.any(
      (b) => b.blockerId == me && b.blockedId == other,
    );
    return _with(remaining, [
      ...blocks,
      if (!already) Block(blockerId: me, blockedId: other, createdAt: at),
    ])._unlinked(me, other);
  }
}
