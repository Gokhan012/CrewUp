import '../../../core/turkish_text.dart';
import '../../events/domain/event.dart';
import 'friend_groups.dart';
import 'friendship.dart';

class Friend {
  const Friend({
    required this.profile,
    this.sharedEventIds = const [],
    this.mutualFriends = const [],
    this.favorite = false,
    this.lastSharedEventTitle,
  });

  final PublicProfile profile;

  final bool favorite;

  final String? lastSharedEventTitle;

  final List<String> sharedEventIds;

  final List<PublicProfile> mutualFriends;
}

class FriendRequest {
  const FriendRequest({required this.profile, required this.sentAt});

  final PublicProfile profile;
  final DateTime sentAt;
}

class Suggestion {
  const Suggestion({
    required this.profile,
    required this.mutualFriends,
    required this.sharedEvents,
    this.requested = false,
    this.mutualNames = const [],
    this.sharedEventTitle,
  });

  final PublicProfile profile;
  final int mutualFriends;
  final int sharedEvents;

  final List<String> mutualNames;

  final String? sharedEventTitle;

  final bool requested;
}

enum Relation { none, friend, outgoing, incoming }

class UserMatch {
  const UserMatch({
    required this.profile,
    required this.mutualFriends,
    required this.relation,
  });

  final PublicProfile profile;
  final int mutualFriends;
  final Relation relation;
}

class BlockedUser {
  const BlockedUser({required this.profile, required this.since});

  final PublicProfile profile;
  final DateTime since;
}

class FriendsOverview {
  const FriendsOverview({
    this.friends = const [],
    this.incoming = const [],
    this.outgoing = const [],
    this.suggestions = const [],
    this.groups = const [],
    this.blocked = const [],
    this.hiddenSuggestions = 0,
  });

  final List<Friend> friends;
  final List<FriendRequest> incoming;
  final List<FriendRequest> outgoing;
  final List<Suggestion> suggestions;

  final List<FriendGroup> groups;
  final List<BlockedUser> blocked;

  final int hiddenSuggestions;

  Friend? friend(String userId) {
    for (final f in friends) {
      if (f.profile.id == userId) return f;
    }
    return null;
  }
}

int _byName(PublicProfile a, PublicProfile b) =>
    compareTurkish(a.fullName, b.fullName);

List<PublicProfile> sortProfiles(Iterable<PublicProfile> profiles) =>
    [...profiles]..sort(_byName);

List<Suggestion> rankSuggestions({
  required String me,
  required Iterable<PublicProfile> people,
  required FriendGraph graph,
  required Map<String, int> sharedEvents,
  String? Function(String id)? firstName,
  Map<String, String> sharedEventTitles = const {},
}) {
  final myFriends = graph.friendsOf(me);
  final hidden = graph.hiddenOf(me);
  final result = <Suggestion>[];
  for (final p in people) {
    if (p.id == me ||
        myFriends.contains(p.id) ||
        hidden.contains(p.id) ||
        graph.isBlocked(me, p.id)) {
      continue;
    }
    final link = graph.between(me, p.id);
    if (link != null && link.addresseeId == me) continue;
    final requested = link != null;
    final mutualIds = graph.mutualFriends(me, p.id);
    final mutual = mutualIds.length;
    final shared = sharedEvents[p.id] ?? 0;
    if (mutual == 0 && shared == 0 && !requested) continue;
    result.add(
      Suggestion(
        profile: p,
        mutualFriends: mutual,
        sharedEvents: shared,
        requested: requested,
        mutualNames: [for (final id in mutualIds) ?firstName?.call(id)]
          ..sort(compareTurkish),
        sharedEventTitle: sharedEventTitles[p.id],
      ),
    );
  }
  return result..sort(compareSuggestions);
}

int compareSuggestions(Suggestion a, Suggestion b) {
  final byMutual = b.mutualFriends.compareTo(a.mutualFriends);
  if (byMutual != 0) return byMutual;
  final byShared = b.sharedEvents.compareTo(a.sharedEvents);
  return byShared != 0 ? byShared : _byName(a.profile, b.profile);
}

const userSearchMinLength = 2;

List<UserMatch> searchPeople({
  required String me,
  required String query,
  required Iterable<PublicProfile> people,
  required FriendGraph graph,
}) {
  final q = turkishLowerCase(query.trim());
  if (q.runes.length < userSearchMinLength) return const [];
  return [
    for (final p in people)
      if (p.id != me &&
          !graph.isBlocked(me, p.id) &&
          turkishLowerCase(p.fullName).contains(q))
        UserMatch(
          profile: p,
          mutualFriends: graph.mutualFriends(me, p.id).length,
          relation: _relation(me, p.id, graph),
        ),
  ]..sort((a, b) => _byName(a.profile, b.profile));
}

Relation _relation(String me, String other, FriendGraph graph) {
  final f = graph.between(me, other);
  if (f == null) return Relation.none;
  if (f.status == FriendshipStatus.accepted) return Relation.friend;
  return f.requesterId == me ? Relation.outgoing : Relation.incoming;
}

List<Friend> filterFriends(List<Friend> friends, String query) {
  final q = turkishLowerCase(query.trim());
  if (q.isEmpty) return friends;
  return [
    for (final f in friends)
      if (turkishLowerCase(f.profile.fullName).contains(q)) f,
  ];
}

List<PublicProfile> profilesByName(
  Iterable<String> ids,
  PublicProfile? Function(String id) lookup,
) => [for (final id in ids) ?lookup(id)]..sort(_byName);

List<Friend> sortFriends(Iterable<Friend> friends) =>
    [...friends]..sort((a, b) {
      if (a.favorite != b.favorite) return a.favorite ? -1 : 1;
      return _byName(a.profile, b.profile);
    });

enum FriendFilter { all, favorites, sharedEvents, groups }

List<Friend> applyFriendFilter(List<Friend> friends, FriendFilter filter) =>
    switch (filter) {
      FriendFilter.favorites => [
        for (final f in friends)
          if (f.favorite) f,
      ],
      FriendFilter.sharedEvents => [
        for (final f in friends)
          if (f.sharedEventIds.isNotEmpty) f,
      ],
      FriendFilter.all || FriendFilter.groups => friends,
    };

bool canInviteFriend({
  required Event event,
  required String me,
  required String friendId,
  required Iterable<String> memberIds,
  required DateTime now,
}) =>
    event.isOwnedBy(me) &&
    !event.isFinished(now) &&
    !memberIds.contains(friendId);

Event? latestEvent(Iterable<Event> events) {
  Event? best;
  for (final e in events) {
    final at = e.chosenTime ?? e.createdAt;
    if (best == null || at.isAfter(best.chosenTime ?? best.createdAt)) {
      best = e;
    }
  }
  return best;
}
