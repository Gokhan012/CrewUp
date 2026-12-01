import '../../../core/turkish_text.dart';
import '../domain/friend.dart';
import '../domain/friend_groups.dart';
import '../domain/friendship.dart';

typedef AvatarResolver = String? Function(String? path);

class FriendRows {
  const FriendRows(this.avatarUrl);

  final AvatarResolver avatarUrl;

  static DateTime _time(Object? value) =>
      DateTime.parse(value as String).toLocal();

  static int _int(Object? value) => (value as num?)?.toInt() ?? 0;

  static List<String> _ids(Object? value) => [
    for (final id in value as List<dynamic>? ?? const []) id as String,
  ];

  static Iterable<Map<String, dynamic>> _list(Object? value) =>
      (value as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>();

  PublicProfile profile(Map<String, dynamic> row) => PublicProfile(
    id: row['id'] as String,
    fullName: (row['full_name'] as String?) ?? '',
    avatarUrl: avatarUrl(row['avatar_url'] as String?),
  );

  Iterable<(PublicProfile, Map<String, dynamic>)> _people(Object? value) sync* {
    for (final row in _list(value)) {
      if (row['profile'] case final Map<String, dynamic> p) {
        yield (profile(p), row);
      }
    }
  }

  List<FriendRequest> _requests(Object? value) => [
    for (final (profile, row) in _people(value))
      FriendRequest(profile: profile, sentAt: _time(row['sent_at'])),
  ]..sort((a, b) => b.sentAt.compareTo(a.sentAt));

  FriendsOverview overview(Map<String, dynamic> json) => FriendsOverview(
    friends: sortFriends([
      for (final (p, row) in _people(json['friends']))
        Friend(
          profile: p,
          favorite: row['favorite'] as bool? ?? false,
          sharedEventIds: _ids(row['shared_event_ids']),
          lastSharedEventTitle: row['last_shared_event_title'] as String?,
          mutualFriends: sortProfiles(
            _list(row['mutual_friends']).map(profile),
          ),
        ),
    ]),
    incoming: _requests(json['incoming']),
    outgoing: _requests(json['outgoing']),
    suggestions: [
      for (final (p, row) in _people(json['suggestions'])) _suggestion(p, row),
    ]..sort(compareSuggestions),
    groups: sortGroups(_list(json['groups']).map(group)),
    blocked: [
      for (final (p, row) in _people(json['blocked']))
        BlockedUser(profile: p, since: _time(row['since'])),
    ]..sort((a, b) => b.since.compareTo(a.since)),
    hiddenSuggestions: _int(json['hidden_suggestions']),
  );

  Suggestion _suggestion(PublicProfile p, Map<String, dynamic> row) {
    final mutual = _list(row['mutual_friends']).map(profile).toList();
    return Suggestion(
      profile: p,
      mutualFriends: mutual.length,
      sharedEvents: _int(row['shared_events']),
      requested: row['requested'] as bool? ?? false,
      mutualNames: [for (final m in mutual) m.firstName]..sort(compareTurkish),
      sharedEventTitle: row['shared_event_title'] as String?,
    );
  }

  static FriendGroup group(Map<String, dynamic> row) => FriendGroup(
    id: row['id'] as String,
    ownerId: row['owner_id'] as String,
    name: row['name'] as String,
    memberIds: _ids(row['member_ids']),
  );

  List<UserMatch> matches(Object? json) => [
    for (final (p, row) in _people(json))
      UserMatch(
        profile: p,
        mutualFriends: _int(row['mutual_friends']),
        relation: Relation.values.firstWhere(
          (r) => r.name == row['relation'],
          orElse: () => Relation.none,
        ),
      ),
  ]..sort((a, b) => compareTurkish(a.profile.fullName, b.profile.fullName));
}
