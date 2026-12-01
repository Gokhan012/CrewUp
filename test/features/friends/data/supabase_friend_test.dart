import 'dart:io';

import 'package:etkinlik_organizatoru/features/friends/data/friend_rows.dart';
import 'package:etkinlik_organizatoru/features/friends/data/supabase_friend_errors.dart';
import 'package:etkinlik_organizatoru/features/friends/domain/friend.dart';
import 'package:etkinlik_organizatoru/features/friends/domain/friendship.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('errors', () {
    FriendFailure raised(String code) =>
        mapFriendError(PostgrestException(message: code, code: 'P0001'));
    expect(raised('SELF'), isA<SelfFriendship>());
    expect(raised('USER_NOT_FOUND'), isA<UserNotFound>());
    expect(raised('FRIENDSHIP_EXISTS'), isA<FriendshipExists>());
    expect(raised('REQUEST_NOT_FOUND'), isA<RequestNotFound>());
    expect(raised('NOT_ADDRESSEE'), isA<NotAddressee>());
    expect(raised('NOT_FRIENDS'), isA<NotFriends>());
    expect(raised('FRIEND_BLOCKED'), isA<FriendBlocked>());
    expect(raised('NOT_BLOCKED'), isA<NotBlocked>());
    expect(raised('NOT_EVENT_OWNER'), isA<NotEventOwnerToInvite>());
    expect(raised('EVENT_FINISHED'), isA<EventFinishedForInvite>());
    expect(raised('ALREADY_EVENT_MEMBER'), isA<AlreadyEventMember>());
    expect(raised('GROUP_NAME_INVALID'), isA<GroupNameInvalid>());
    expect(raised('TOO_MANY_GROUPS'), isA<TooManyGroups>());
    expect(raised('TOO_MANY_GROUP_MEMBERS'), isA<TooManyGroupMembers>());
    expect(raised('GROUP_MEMBER_NOT_FRIEND'), isA<GroupMemberNotFriend>());
    expect(raised('GROUP_NOT_FOUND'), isA<GroupNotFound>());
    expect(raised('INVALID_FRIEND_CODE'), isA<InvalidFriendCode>());
    expect(raised('FRIEND_CODE_NOT_FOUND'), isA<FriendCodeNotFound>());
    expect(raised('OWN_FRIEND_CODE'), isA<OwnFriendCode>());
    expect(raised('ALREADY_FRIENDS'), isA<AlreadyFriends>());
    expect(raised('NEW'), isA<UnknownFriendFailure>());
    expect(
      mapFriendError(const SocketException('x')),
      isA<FriendNetworkFailure>(),
    );
  });

  final rows = FriendRows((path) => path == null ? null : 'https://cdn/$path');

  Map<String, dynamic> person(String id, String name, [String? avatar]) => {
    'id': id,
    'full_name': name,
    'avatar_url': avatar,
  };

  test('overview: sorted like the fake', () {
    final o = rows.overview({
      'friends': [
        {
          'profile': person('u3', 'Zeynep Çelik'),
          'favorite': true,
          'shared_event_ids': ['e1'],
          'last_shared_event_title': 'Piknik',
          'mutual_friends': [person('u5', 'Şule Ak'), person('u4', 'Çınar Ak')],
        },
        {
          'profile': person('u2', 'Can Demir', 'u2/x.jpg'),
          'favorite': false,
          'shared_event_ids': <dynamic>[],
          'last_shared_event_title': null,
          'mutual_friends': <dynamic>[],
        },
      ],
      'incoming': [
        {
          'profile': person('u6', 'Eski'),
          'sent_at': '2026-11-19T07:30:00+00:00',
        },
        {
          'profile': person('u7', 'Yeni'),
          'sent_at': '2026-11-20T07:30:00+00:00',
        },
        {'profile': null, 'sent_at': '2026-11-20T07:30:00+00:00'},
      ],
      'outgoing': <dynamic>[],
      'suggestions': [
        {
          'profile': person('u8', 'Ali'),
          'mutual_friends': <dynamic>[],
          'shared_events': 3,
          'shared_event_title': 'Kamp',
          'requested': false,
        },
        {
          'profile': person('u9', 'Veli'),
          'mutual_friends': [person('u2', 'Can Demir')],
          'shared_events': 0,
          'shared_event_title': null,
          'requested': true,
        },
      ],
      'groups': [
        {
          'id': 'g1',
          'owner_id': 'u1',
          'name': 'Ekip',
          'member_ids': ['u3', 'u2'],
        },
      ],
      'blocked': [
        {
          'profile': person('u10', 'Engelli'),
          'since': '2026-11-20T07:30:00+00:00',
        },
      ],
      'hidden_suggestions': 2,
    });
    expect(o.friends.map((f) => f.profile.id), ['u3', 'u2']);
    expect(o.friends.last.profile.avatarUrl, 'https://cdn/u2/x.jpg');
    expect(o.friends.first.profile.avatarUrl, isNull);
    expect(o.friends.first.mutualFriends.map((p) => p.id), ['u4', 'u5']);
    expect(o.friends.first.lastSharedEventTitle, 'Piknik');
    expect(o.incoming.map((r) => r.profile.id), ['u7', 'u6']);
    expect(o.suggestions.map((s) => s.profile.id), ['u9', 'u8']);
    expect(o.suggestions.first.mutualNames, ['Can']);
    expect(o.suggestions.first.requested, isTrue);
    expect(o.groups.single.memberIds, ['u3', 'u2']);
    expect(o.blocked.single.profile.id, 'u10');
    expect(o.hiddenSuggestions, 2);
  });

  test('empty overview and search results', () {
    final o = rows.overview(const {});
    expect(o.friends, isEmpty);
    expect(o.suggestions, isEmpty);
    expect(o.hiddenSuggestions, 0);
    final matches = rows.matches([
      {
        'profile': person('u2', 'Şule'),
        'mutual_friends': 1,
        'relation': 'incoming',
      },
      {
        'profile': person('u3', 'Can'),
        'mutual_friends': 0,
        'relation': 'later',
      },
    ]);
    expect(matches.map((m) => m.profile.id), ['u3', 'u2']);
    expect(matches.map((m) => m.relation), [Relation.none, Relation.incoming]);
    expect(rows.matches(null), isEmpty);
  });
}
