import '../../../core/domain_failure.dart';
import 'friend_groups.dart';

/// The only fields of another user the friends feature shows (friends,
/// suggestions, search): never the e-mail or anything else.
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

/// A friend request ([FriendshipStatus.pending]) or a friendship. One row
/// per pair of users, whoever asked first. Maps to a future `friendships`
/// table (step 7e).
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

  /// When the addressee accepted.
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

/// [blockerId] blocked [blockedId]. Maps to a future `blocks` table.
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

/// Errors of friend actions. The fake throws them; a future Supabase
/// implementation maps its codes to the same set.
sealed class FriendFailure implements DomainFailure {
  const FriendFailure();
}

final class SelfFriendship extends FriendFailure {
  const SelfFriendship();
}

final class UserNotFound extends FriendFailure {
  const UserNotFound();
}

/// A request or friendship between the two already exists.
final class FriendshipExists extends FriendFailure {
  const FriendshipExists();
}

final class RequestNotFound extends FriendFailure {
  const RequestNotFound();
}

/// Only the addressee accepts or declines; only the requester cancels.
final class NotAddressee extends FriendFailure {
  const NotAddressee();
}

final class NotFriends extends FriendFailure {
  const NotFriends();
}

/// One of the two blocked the other.
final class FriendBlocked extends FriendFailure {
  const FriendBlocked();
}

/// Inviting to an event: only its owner.
final class NotEventOwnerToInvite extends FriendFailure {
  const NotEventOwnerToInvite();
}

/// Inviting to an event that has finished.
final class EventFinishedForInvite extends FriendFailure {
  const EventFinishedForInvite();
}

/// Inviting someone who is already a member of the event.
final class AlreadyEventMember extends FriendFailure {
  const AlreadyEventMember();
}

/// A group name must have 1-30 characters.
final class GroupNameInvalid extends FriendFailure {
  const GroupNameInvalid();
}

/// At most [FriendGroup.maxGroups] groups per user.
final class TooManyGroups extends FriendFailure {
  const TooManyGroups();
}

/// At most [FriendGroup.maxMembers] members per group.
final class TooManyGroupMembers extends FriendFailure {
  const TooManyGroupMembers();
}

/// Only accepted friends can be in a group.
final class GroupMemberNotFriend extends FriendFailure {
  const GroupMemberNotFriend();
}

final class GroupNotFound extends FriendFailure {
  const GroupNotFound();
}

/// Unblocking someone I did not block.
final class NotBlocked extends FriendFailure {
  const NotBlocked();
}

/// A friend code that is not 8 characters of the code alphabet.
final class InvalidFriendCode extends FriendFailure {
  const InvalidFriendCode();
}

/// A well-formed friend code that belongs to nobody.
final class FriendCodeNotFound extends FriendFailure {
  const FriendCodeNotFound();
}

/// My own friend code.
final class OwnFriendCode extends FriendFailure {
  const OwnFriendCode();
}

/// Adding someone who is already a friend.
final class AlreadyFriends extends FriendFailure {
  const AlreadyFriends();
}

final class UnknownFriendFailure extends FriendFailure {
  const UnknownFriendFailure([this.cause]);

  final Object? cause;
}

/// The friendships and blocks of everyone, plus each user's favorites,
/// groups and hidden suggestions, with the rules. Pure: every action
/// returns a new graph or throws a [FriendFailure]. Ending a friendship
/// (unfriend, block) also takes the person out of favorites and groups,
/// both ways.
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

  /// Owner id → favorite friend ids.
  final Map<String, Set<String>> favorites;
  final List<FriendGroup> groups;

  /// Owner id → ids hidden from their suggestions ("Gizle").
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

  /// Pending requests to [userId].
  List<Friendship> incoming(String userId) => [
    for (final f in friendships)
      if (f.status == FriendshipStatus.pending && f.addresseeId == userId) f,
  ];

  /// Pending requests from [userId].
  List<Friendship> outgoing(String userId) => [
    for (final f in friendships)
      if (f.status == FriendshipStatus.pending && f.requesterId == userId) f,
  ];

  /// Only friends message each other, and not when either blocked.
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

  /// Without [a] in [b]'s favorites and groups, and the other way round.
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

  // Favorites.

  bool isFavorite(String me, String other) =>
      favorites[me]?.contains(other) ?? false;

  /// Stars or unstars a friend of [me].
  FriendGraph toggleFavorite(String me, String friendId) {
    if (!areFriends(me, friendId)) throw const NotFriends();
    final mine = {...?favorites[me]};
    mine.contains(friendId) ? mine.remove(friendId) : mine.add(friendId);
    return _copy(favorites: {...favorites, me: mine});
  }

  // Groups.

  /// [me]'s groups by name.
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

  /// Distinct [memberIds], all friends of [me], at most the limit.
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

  // Suggestions.

  Set<String> hiddenOf(String me) => hidden[me] ?? const {};

  /// "Gizle": [other] is no longer suggested to [me].
  FriendGraph hideSuggestion(String me, String other) => _copy(
    hidden: {
      ...hidden,
      me: {...hiddenOf(me), other},
    },
  );

  /// "Gizlenenleri göster": every hidden suggestion comes back.
  FriendGraph restoreSuggestions(String me) =>
      _copy(hidden: {...hidden, me: const {}});

  // Blocks.

  /// The people [me] blocked, newest first.
  List<Block> blockedBy(String me) => [
    for (final b in blocks)
      if (b.blockerId == me) b,
  ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  /// Lifts [me]'s block of [other]. The friendship does not come back.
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

  /// [from] asks [to]. No self requests, no second row for a pair, nothing
  /// between blocked users.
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

  /// Only the addressee ([me]) accepts [requesterId]'s request.
  FriendGraph accept(String me, String requesterId, DateTime at) {
    final f = _pending(me, requesterId);
    if (f.addresseeId != me) throw const NotAddressee();
    return _with([
      for (final x in friendships) identical(x, f) ? x.accept(at) : x,
    ]);
  }

  /// Only the addressee ([me]) declines.
  FriendGraph decline(String me, String requesterId) {
    final f = _pending(me, requesterId);
    if (f.addresseeId != me) throw const NotAddressee();
    return _with([...friendships]..remove(f));
  }

  /// Only the requester ([me]) cancels their request to [addresseeId].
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

  /// Blocks [other]: the friendship and any request between the two go,
  /// both ways. Blocking twice changes nothing.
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
