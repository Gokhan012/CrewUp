import 'package:etkinlik_organizatoru/features/friends/domain/friend.dart';
import 'package:etkinlik_organizatoru/features/friends/domain/friendship.dart';
import 'package:flutter_test/flutter_test.dart';

final _t = DateTime(2026, 11, 23, 10);

PublicProfile _p(String id, String name) =>
    PublicProfile(id: id, fullName: name);

FriendGraph _friends(List<(String, String)> pairs) {
  var g = const FriendGraph();
  for (final (a, b) in pairs) {
    g = g.sendRequest(a, b, _t).accept(b, a, _t);
  }
  return g;
}

void main() {
  group('requests', () {
    test('send, accept by the addressee only', () {
      var g = const FriendGraph().sendRequest('a', 'b', _t);
      expect(g.incoming('b').single.requesterId, 'a');
      expect(g.outgoing('a').single.addresseeId, 'b');
      expect(() => g.accept('a', 'b', _t), throwsA(isA<NotAddressee>()));
      g = g.accept('b', 'a', _t);
      expect(g.areFriends('a', 'b'), isTrue);
      expect(g.between('a', 'b')!.respondedAt, _t);
      expect(g.incoming('b'), isEmpty);
    });

    test('no self-friendship, no duplicate pair (either direction)', () {
      final g = const FriendGraph().sendRequest('a', 'b', _t);
      expect(() => g.sendRequest('a', 'a', _t), throwsA(isA<SelfFriendship>()));
      expect(
        () => g.sendRequest('a', 'b', _t),
        throwsA(isA<FriendshipExists>()),
      );
      expect(
        () => g.sendRequest('b', 'a', _t),
        throwsA(isA<FriendshipExists>()),
      );
      final friends = g.accept('b', 'a', _t);
      expect(
        () => friends.sendRequest('b', 'a', _t),
        throwsA(isA<FriendshipExists>()),
      );
    });

    test('decline by the addressee, cancel by the requester', () {
      final g = const FriendGraph().sendRequest('a', 'b', _t);
      expect(() => g.decline('a', 'b'), throwsA(isA<NotAddressee>()));
      expect(() => g.cancel('b', 'a'), throwsA(isA<NotAddressee>()));
      expect(g.decline('b', 'a').friendships, isEmpty);
      expect(g.cancel('a', 'b').friendships, isEmpty);
      expect(
        () => const FriendGraph().accept('b', 'a', _t),
        throwsA(isA<RequestNotFound>()),
      );
    });

    test('unfriend only friends', () {
      final g = _friends([('a', 'b')]);
      expect(g.unfriend('b', 'a').areFriends('a', 'b'), isFalse);
      expect(
        () => const FriendGraph().sendRequest('a', 'c', _t).unfriend('a', 'c'),
        throwsA(isA<NotFriends>()),
      );
    });
  });

  group('block', () {
    test('removes friendship and pending requests both ways', () {
      var g = _friends([('a', 'b')])
          .sendRequest('c', 'a', _t)
          .sendRequest('a', 'd', _t);
      g = g.block('a', 'b', _t).block('a', 'c', _t).block('d', 'a', _t);
      expect(g.friendships, isEmpty);
      expect(g.isBlocked('a', 'b'), isTrue);
      expect(g.isBlocked('b', 'a'), isTrue);
      expect(g.isBlocked('a', 'd'), isTrue);
      // Twice is the same.
      expect(g.block('a', 'b', _t).blocks.length, g.blocks.length);
    });

    test('blocked users cannot request or message', () {
      final g = _friends([('a', 'b')]);
      expect(g.canMessage('a', 'b'), isTrue);
      final blocked = g.block('b', 'a', _t);
      expect(blocked.canMessage('a', 'b'), isFalse);
      expect(
        () => blocked.sendRequest('a', 'b', _t),
        throwsA(isA<FriendBlocked>()),
      );
      expect(
        () => blocked.sendRequest('b', 'a', _t),
        throwsA(isA<FriendBlocked>()),
      );
      expect(() => g.block('a', 'a', _t), throwsA(isA<SelfFriendship>()));
      // Not friends: no messages either.
      expect(const FriendGraph().canMessage('a', 'c'), isFalse);
    });
  });

  group('suggestions', () {
    final people = [
      _p('me', 'Arda'),
      _p('f1', 'Bora'),
      _p('f2', 'Cem'),
      _p('z', 'Zeynep'), // 2 mutual
      _p('e', 'Emre'), // 1 mutual, 0 shared
      _p('c', 'Çağla'), // 1 mutual, 0 shared: before Emre by name
      _p('d', 'Deniz'), // 1 mutual, 2 shared: first among the 1s
      _p('s', 'Sema'), // 0 mutual, 1 shared
      _p('x', 'Xavier'), // nothing in common: not suggested
      _p('in', 'İnci'), // asked me: under requests, not here
      _p('out', 'Oya'), // I asked: shown as requested
      _p('bl', 'Burak'), // blocked
    ];
    final graph =
        _friends([
              ('me', 'f1'),
              ('me', 'f2'),
              ('f1', 'z'),
              ('f2', 'z'),
              ('f1', 'e'),
              ('f2', 'c'),
              ('f1', 'd'),
              ('f1', 'bl'),
              ('f1', 'in'),
            ])
            .sendRequest('in', 'me', _t)
            .sendRequest('me', 'out', _t)
            .block('bl', 'me', _t);

    test('mutual friends, then shared events, then name', () {
      final s = rankSuggestions(
        me: 'me',
        people: people,
        graph: graph,
        sharedEvents: const {'d': 2, 's': 1, 'f1': 5},
      );
      expect(s.map((x) => x.profile.id), ['z', 'd', 'c', 'e', 's', 'out']);
      expect(s.first.mutualFriends, 2);
      expect(s[1].sharedEvents, 2);
      expect(s.last.requested, isTrue);
      expect(s.where((x) => x.requested).map((x) => x.profile.id), ['out']);
    });

    test('only limited fields are exposed', () {
      final s = rankSuggestions(
        me: 'me',
        people: people,
        graph: graph,
        sharedEvents: const {},
      ).first;
      // A PublicProfile has no e-mail; the row shows name and counts.
      expect(s.profile, isA<PublicProfile>());
      expect(s.profile.fullName, 'Zeynep');
    });
  });

  group('user search', () {
    final people = [
      _p('me', 'Arda'),
      _p('a', 'İpek Işık'),
      _p('b', 'Ilgın'),
      _p('c', 'Can'),
    ];
    final graph = _friends([('me', 'c')]).sendRequest('a', 'me', _t);

    test('at least 2 characters; Turkish case; relation', () {
      List<String> ids(String q) => searchPeople(
        me: 'me',
        query: q,
        people: people,
        graph: graph,
      ).map((m) => m.profile.id).toList();
      expect(ids('i'), isEmpty);
      expect(ids('ip'), ['a']);
      expect(ids('IŞIK'), ['a']);
      expect(ids('ılg'), ['b']);
      expect(ids('ar'), isEmpty); // never me
      final ipek = searchPeople(
        me: 'me',
        query: 'ipek',
        people: people,
        graph: graph,
      ).single;
      expect(ipek.relation, Relation.incoming);
      final can = searchPeople(
        me: 'me',
        query: 'can',
        people: people,
        graph: graph,
      ).single;
      expect(can.relation, Relation.friend);
    });

    test('blocked users are not found', () {
      final blocked = graph.block('me', 'b', _t);
      expect(
        searchPeople(me: 'me', query: 'ılgın', people: people, graph: blocked),
        isEmpty,
      );
    });
  });

  test('filterFriends: Turkish case-insensitive', () {
    final list = [
      Friend(profile: _p('a', 'İpek Tan')),
      Friend(profile: _p('b', 'Can Ilgın')),
    ];
    expect(filterFriends(list, 'ipek').single.profile.id, 'a');
    expect(filterFriends(list, 'ILGIN').single.profile.id, 'b');
    expect(filterFriends(list, ' '), hasLength(2));
  });
}
