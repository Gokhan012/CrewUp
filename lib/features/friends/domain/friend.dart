import '../../../core/turkish_text.dart';
import '../../events/domain/event.dart';
import 'friend_groups.dart';
import 'friendship.dart';

/// An accepted friend as the friends tab shows them.
class Friend {
  const Friend({
    required this.profile,
    this.sharedEventIds = const [],
    this.mutualFriends = const [],
    this.favorite = false,
    this.lastSharedEventTitle,
  });

  final PublicProfile profile;

  /// Starred: pinned on top of "Arkadaşlarım".
  final bool favorite;

  /// Title of our most recent shared event ("Son: Ev Partisi").
  final String? lastSharedEventTitle;

  /// Events we are both members of, in the order of my event list.
  final List<String> sharedEventIds;

  /// Friends we have in common, by name.
  final List<PublicProfile> mutualFriends;
}

/// A pending request with the other person's limited profile.
class FriendRequest {
  const FriendRequest({required this.profile, required this.sentAt});

  final PublicProfile profile;
  final DateTime sentAt;
}

/// "Tanıyor olabileceğin kişiler": only the name/avatar ([profile]) and
/// counts are shown, never other details.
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

  /// First names of the mutual friends, Turkish order (for the reason
  /// line: "Selin ve 2 kişi daha ortak arkadaşın").
  final List<String> mutualNames;

  /// A shared event's title when there is no mutual friend ("Ev Partisi
  /// etkinliğinde birliktesiniz").
  final String? sharedEventTitle;

  /// I already sent a request ("İstek gönderildi", can be undone).
  final bool requested;
}

enum Relation { none, friend, outgoing, incoming }

/// A "Kullanıcı ara" result.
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

/// Someone I blocked ("Engellenenler").
class BlockedUser {
  const BlockedUser({required this.profile, required this.since});

  final PublicProfile profile;
  final DateTime since;
}

/// Everything the friends tab shows for one user.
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

  /// Favorites first, then by name ([sortFriends]).
  final List<Friend> friends;
  final List<FriendRequest> incoming;
  final List<FriendRequest> outgoing;
  final List<Suggestion> suggestions;

  /// My groups, by name.
  final List<FriendGroup> groups;
  final List<BlockedUser> blocked;

  /// How many suggestions I hid ("Gizlenenleri göster").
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

/// People [me] might know, best first: most mutual friends, then most
/// shared events, then name (Turkish order). Only people with a mutual
/// friend or a shared event, plus those I already asked (shown as
/// "İstek gönderildi"). Never me, my friends, people who asked me (they
/// are under "İstekler") or anyone blocked either way.
/// People I hid ("Gizle") are left out too. [firstName] and
/// [sharedEventTitles] fill the reason line.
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
    if (link != null && link.addresseeId == me) continue; // asked me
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
  return result..sort((a, b) {
    final byMutual = b.mutualFriends.compareTo(a.mutualFriends);
    if (byMutual != 0) return byMutual;
    final byShared = b.sharedEvents.compareTo(a.sharedEvents);
    return byShared != 0 ? byShared : _byName(a.profile, b.profile);
  });
}

/// Minimum query length for "Kullanıcı ara".
const userSearchMinLength = 2;

/// Users whose name contains [query] (Turkish case-insensitive), by name;
/// none below [userSearchMinLength] characters. Never me or anyone blocked
/// either way.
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

/// Friends whose name contains [query], ignoring case the Turkish way
/// ("İ"/"i", "I"/"ı"); an empty query keeps everyone.
List<Friend> filterFriends(List<Friend> friends, String query) {
  final q = turkishLowerCase(query.trim());
  if (q.isEmpty) return friends;
  return [
    for (final f in friends)
      if (turkishLowerCase(f.profile.fullName).contains(q)) f,
  ];
}

/// [ids] as profiles by name, skipping unknown ones.
List<PublicProfile> profilesByName(
  Iterable<String> ids,
  PublicProfile? Function(String id) lookup,
) => [for (final id in ids) ?lookup(id)]..sort(_byName);

/// Favorites first, then everyone by name (Turkish order).
List<Friend> sortFriends(Iterable<Friend> friends) =>
    [...friends]..sort((a, b) {
      if (a.favorite != b.favorite) return a.favorite ? -1 : 1;
      return _byName(a.profile, b.profile);
    });

/// The chips of "Arkadaşlarım". [FriendFilter.groups] shows groups instead
/// of people.
enum FriendFilter { all, favorites, sharedEvents, groups }

/// [friends] for a person filter ([FriendFilter.groups] keeps everyone).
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

/// Whether [me] can invite [friendId] to [event]: my own event, not
/// finished at [now], and the friend is not a member yet.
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

/// The most recent of [events] (chosen time, else creation), or null.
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
