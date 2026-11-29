import 'package:etkinlik_organizatoru/features/events/domain/event.dart';
import 'package:etkinlik_organizatoru/features/events/domain/invite_code.dart';
import 'package:etkinlik_organizatoru/features/friends/domain/friend.dart';
import 'package:etkinlik_organizatoru/features/friends/domain/friend_groups.dart';
import 'package:etkinlik_organizatoru/features/friends/domain/friendship.dart';
import 'package:etkinlik_organizatoru/features/friends/presentation/friends_strings.dart';
import 'package:flutter_test/flutter_test.dart';

// Step 8f: favorites, groups, friend codes, hidden suggestions, unblock
// and invite eligibility.

final _t = DateTime(2026, 11, 23, 10);

/// a-b, a-c, a-d friends; b-c friends; e only knows b and c.
FriendGraph _graph() {
  var g = const FriendGraph();
  for (final (x, y) in [
    ('a', 'b'),
    ('a', 'c'),
    ('a', 'd'),
    ('b', 'c'),
    ('e', 'b'),
    ('e', 'c'),
    ('f', 'b'),
  ]) {
    g = g.sendRequest(x, y, _t).accept(y, x, _t);
  }
  return g;
}

PublicProfile _p(String id, String name) =>
    PublicProfile(id: id, fullName: name);

Friend _f(String id, String name, {bool favorite = false}) =>
    Friend(profile: _p(id, name), favorite: favorite);

void main() {
  group('favorites', () {
    test('only friends; toggling twice undoes', () {
      var g = _graph().toggleFavorite('a', 'c');
      expect(g.isFavorite('a', 'c'), isTrue);
      expect(g.isFavorite('c', 'a'), isFalse);
      expect(g.toggleFavorite('a', 'c').isFavorite('a', 'c'), isFalse);
      expect(() => g.toggleFavorite('a', 'e'), throwsA(isA<NotFriends>()));
    });

    test('favorites pinned on top, then Turkish name order', () {
      final sorted = sortFriends([
        _f('1', 'Zeynep'),
        _f('2', 'Çağla'),
        _f('3', 'Ümit', favorite: true),
        _f('4', 'Can'),
        _f('5', 'İrem', favorite: true),
      ]);
      expect(sorted.map((f) => f.profile.fullName), [
        'İrem',
        'Ümit',
        'Can',
        'Çağla',
        'Zeynep',
      ]);
    });

    test('filters: favorites and shared events', () {
      final friends = [
        _f('1', 'Ali', favorite: true),
        Friend(profile: _p('2', 'Bora'), sharedEventIds: const ['e1']),
      ];
      expect(
        applyFriendFilter(friends, FriendFilter.favorites).single.profile.id,
        '1',
      );
      expect(
        applyFriendFilter(friends, FriendFilter.sharedEvents).single.profile.id,
        '2',
      );
      expect(applyFriendFilter(friends, FriendFilter.all), hasLength(2));
    });
  });

  group('groups', () {
    test('name 1-30 characters, trimmed; friends only; no duplicates', () {
      final g = _graph();
      expect(
        () => g.createGroup('a', 'g1', '   ', ['b']),
        throwsA(isA<GroupNameInvalid>()),
      );
      expect(
        () => g.createGroup('a', 'g1', 'x' * 31, ['b']),
        throwsA(isA<GroupNameInvalid>()),
      );
      expect(
        () => g.createGroup('a', 'g1', 'Ekip', ['e']),
        throwsA(isA<GroupMemberNotFriend>()),
      );
      final created = g.createGroup('a', 'g1', '  Ekip ', ['b', 'c', 'b']);
      final group = created.groupsOf('a').single;
      expect(group.name, 'Ekip');
      expect(group.memberIds, ['b', 'c']);
      expect(created.groupsOf('b'), isEmpty, reason: 'only the owner');
    });

    test('at most 10 groups and 20 members', () {
      var g = _graph();
      for (var i = 0; i < FriendGroup.maxGroups; i++) {
        g = g.createGroup('a', 'g$i', 'Grup $i', const []);
      }
      expect(
        () => g.createGroup('a', 'x', 'Bir tane daha', const []),
        throwsA(isA<TooManyGroups>()),
      );

      var big = const FriendGraph();
      final ids = [for (var i = 0; i < 21; i++) 'p$i'];
      for (final id in ids) {
        big = big.sendRequest('a', id, _t).accept(id, 'a', _t);
      }
      expect(
        () => big.createGroup('a', 'g', 'Kalabalık', ids),
        throwsA(isA<TooManyGroupMembers>()),
      );
      expect(
        big
            .createGroup('a', 'g', 'Kalabalık', ids.take(20).toList())
            .groupsOf('a')
            .single
            .memberIds,
        hasLength(20),
      );
    });

    test('rename, set members and delete only my own groups', () {
      var g = _graph().createGroup('a', 'g1', 'Ekip', ['b']);
      g = g.renameGroup('a', 'g1', 'Yeni ad').setGroupMembers('a', 'g1', [
        'c',
        'd',
      ]);
      expect(g.groupsOf('a').single.name, 'Yeni ad');
      expect(g.groupsOf('a').single.memberIds, ['c', 'd']);
      expect(
        () => g.renameGroup('b', 'g1', 'Benim'),
        throwsA(isA<GroupNotFound>()),
      );
      expect(g.deleteGroup('a', 'g1').groupsOf('a'), isEmpty);
    });

    test('unfriend and block remove the person from groups and favorites', () {
      var g = _graph()
          .createGroup('a', 'g1', 'Ekip', ['b', 'c', 'd'])
          .createGroup('b', 'g2', 'B ekibi', ['a', 'c'])
          .toggleFavorite('a', 'b')
          .toggleFavorite('b', 'a');
      final unfriended = g.unfriend('a', 'b');
      expect(unfriended.groupsOf('a').single.memberIds, ['c', 'd']);
      expect(unfriended.groupsOf('b').single.memberIds, ['c']);
      expect(unfriended.isFavorite('a', 'b'), isFalse);
      expect(unfriended.isFavorite('b', 'a'), isFalse);

      final blocked = g.block('c', 'a', _t);
      expect(blocked.groupsOf('a').single.memberIds, ['b', 'd']);
      expect(blocked.groupsOf('b').single.memberIds, ['a', 'c']);
    });
  });

  group('friend codes', () {
    test('8 characters of the invite alphabet, deterministic, distinct', () {
      final codes = {
        for (var i = 1; i <= 200; i++) FriendCode.forUser('user-$i'),
      };
      expect(codes, hasLength(200));
      for (final code in codes) {
        expect(code, hasLength(FriendCode.length));
        expect(
          code.split('').every(InviteCode.alphabet.contains),
          isTrue,
          reason: code,
        );
      }
      expect(FriendCode.forUser('user-1'), FriendCode.forUser('user-1'));
    });

    test('input: spaces and dashes ignored, ASCII lowercase accepted', () {
      expect(FriendCode.normalize('abcd-efgh'), 'ABCDEFGH');
      expect(FriendCode.normalize(' ABCD EFGH '), 'ABCDEFGH');
      expect(FriendCode.normalize('ABCDEFG'), isNull);
      expect(FriendCode.normalize('ABCDEFG0'), isNull, reason: 'no 0');
      expect(FriendCode.normalize('ABCDEFGI'), isNull, reason: 'no I');
      // Turkish letters are never touched, just invalid.
      expect(FriendCode.normalize('ABCDEFGı'), isNull);
      expect(FriendCode.display('ABCDEFGH'), 'ABCD EFGH');
    });
  });

  group('suggestions', () {
    final people = [
      _p('e', 'Emre'),
      _p('f', 'Furkan'),
      _p('g', 'Gül'),
      _p('h', 'Hande'),
    ];

    test('ranked by mutual friends, then shared events, then name', () {
      final ranked = rankSuggestions(
        me: 'a',
        people: people,
        graph: _graph(),
        sharedEvents: const {'g': 2, 'h': 2},
        firstName: (id) => {'b': 'Bora', 'c': 'Cem'}[id],
        sharedEventTitles: const {'g': 'Ev Partisi', 'h': 'Ev Partisi'},
      );
      expect(ranked.map((s) => s.profile.id), ['e', 'f', 'g', 'h']);
      expect(ranked.first.mutualNames, ['Bora', 'Cem']);
      expect(FriendsStrings.reason(ranked[0]), 'Bora ve Cem ortak arkadaşın');
      expect(FriendsStrings.reason(ranked[1]), 'Bora ortak arkadaşın');
      expect(
        FriendsStrings.reason(ranked[2]),
        'Ev Partisi etkinliğinde birliktesiniz',
      );
      expect(
        FriendsStrings.reason(
          const Suggestion(
            profile: PublicProfile(id: 'x', fullName: 'X'),
            mutualFriends: 3,
            sharedEvents: 0,
            mutualNames: ['Ali', 'Bora', 'Cem'],
          ),
        ),
        'Ali ve 2 kişi daha ortak arkadaşın',
      );
    });

    test('hidden ones disappear until restored', () {
      final g = _graph().hideSuggestion('a', 'e');
      List<String> ids(FriendGraph graph) => [
        for (final s in rankSuggestions(
          me: 'a',
          people: people,
          graph: graph,
          sharedEvents: const {},
        ))
          s.profile.id,
      ];
      expect(ids(g), ['f']);
      expect(ids(g.restoreSuggestions('a')), ['e', 'f']);
      expect(g.hiddenOf('b'), isEmpty, reason: 'per user');
    });
  });

  test('unblock only my own block; the friendship stays gone', () {
    final g = _graph().block('a', 'b', _t);
    expect(() => g.unblock('b', 'a'), throwsA(isA<NotBlocked>()));
    final lifted = g.unblock('a', 'b');
    expect(lifted.isBlocked('a', 'b'), isFalse);
    expect(lifted.areFriends('a', 'b'), isFalse);
    expect(lifted.blockedBy('a'), isEmpty);
  });

  group('invite eligibility', () {
    Event event({String owner = 'a', bool finished = false}) => Event(
      id: 'e1',
      ownerId: owner,
      title: 'Piknik',
      category: EventCategory.picnic,
      inviteCode: 'ABC234',
      createdAt: _t,
      status: finished ? EventStatus.finished : EventStatus.planned,
    );

    test('my own, unfinished event, friend not yet a member', () {
      bool can(Event e, List<String> members) => canInviteFriend(
        event: e,
        me: 'a',
        friendId: 'b',
        memberIds: members,
        now: _t,
      );
      expect(can(event(), ['a']), isTrue);
      expect(can(event(), ['a', 'b']), isFalse);
      expect(can(event(owner: 'c'), ['c']), isFalse);
      expect(can(event(finished: true), ['a']), isFalse);
    });
  });
}
