import 'dart:math';

import 'package:etkinlik_organizatoru/features/auth/data/fake_user_store.dart';
import 'package:etkinlik_organizatoru/features/events/data/fake_event_repository.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_draft.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_member.dart';
import 'package:etkinlik_organizatoru/features/friends/data/fake_friend_repository.dart';
import 'package:etkinlik_organizatoru/features/friends/data/fake_social_store.dart';
import 'package:etkinlik_organizatoru/features/friends/domain/friend.dart';
import 'package:etkinlik_organizatoru/features/friends/domain/friend_groups.dart';
import 'package:etkinlik_organizatoru/features/friends/domain/friendship.dart';
import 'package:flutter_test/flutter_test.dart';

const ece = 'user-1';
const mert = 'user-2';
const selin = 'user-3';
const berk = 'user-4';
const zeynep = 'user-5';
const can = 'user-8';
const ayse = 'user-10';

final now = DateTime(2026, 11, 23, 10);

void main() {
  late FakeUserStore users;
  late FakeEventRepository events;
  late FakeSocialStore social;
  late FakeFriendRepository friends;

  setUp(() {
    users = FakeUserStore();
    events = FakeEventRepository(
      users: users,
      delay: Duration.zero,
      random: Random(1),
      clock: () => now,
    );
    social = FakeSocialStore(clock: () => now);
    friends = FakeFriendRepository(
      social: social,
      events: events,
      users: users,
      delay: Duration.zero,
    );
  });

  tearDown(() {
    social.dispose();
    events.dispose();
  });

  Future<FriendsOverview> overview(String userId) =>
      friends.watchOverview(userId).first;

  group('FakeFriendRepository', () {
    test(
      'seed: Ece has 2 friends, a request each way, ranked suggestions',
      () async {
        final o = await overview(ece);
        expect(o.friends.map((f) => f.profile.fullName), [
          'Mert Kaya',
          'Selin Aydın',
        ]);
        expect(o.incoming.single.profile.id, berk);
        expect(o.outgoing.single.profile.id, can);
        // Zeynep: 2 mutual; Elif and Emre: 1 each (by name); Can: requested.
        expect(o.suggestions.map((s) => s.profile.fullName), [
          'Zeynep Kaya',
          'Elif Demir',
          'Emre Yılmaz',
          'Can Arslan',
        ]);
        expect(o.suggestions.last.requested, isTrue);
        // Mert's detail: events and mutual friends.
        final m = o.friend(mert)!;
        expect(
          m.sharedEventIds,
          containsAll(['event-1', 'event-2', 'event-3']),
        );
        expect(m.mutualFriends.map((p) => p.id), [selin]);
      },
    );

    test('add from suggestions, undo, accept a request', () async {
      await friends.sendRequest(zeynep, userId: ece);
      var o = await overview(ece);
      expect(
        o.suggestions.firstWhere((s) => s.profile.id == zeynep).requested,
        isTrue,
      );
      expect(o.outgoing.map((r) => r.profile.id), contains(zeynep));

      await friends.cancelRequest(zeynep, userId: ece);
      o = await overview(ece);
      expect(o.outgoing.map((r) => r.profile.id), isNot(contains(zeynep)));

      await friends.acceptRequest(berk, userId: ece);
      o = await overview(ece);
      expect(o.friends.map((f) => f.profile.id), contains(berk));
      expect(o.incoming, isEmpty);
      expect(
        (await overview(berk)).friends.map((f) => f.profile.id),
        contains(ece),
      );
    });

    test('rules come through as failures', () async {
      await expectLater(
        friends.sendRequest(ece, userId: ece),
        throwsA(isA<SelfFriendship>()),
      );
      await expectLater(
        friends.sendRequest(mert, userId: ece),
        throwsA(isA<FriendshipExists>()),
      );
      await expectLater(
        friends.acceptRequest(can, userId: ece),
        throwsA(isA<NotAddressee>()),
      );
      await expectLater(
        friends.sendRequest('nobody', userId: ece),
        throwsA(isA<UserNotFound>()),
      );
      await expectLater(
        friends.unfriend(zeynep, userId: ece),
        throwsA(isA<NotFriends>()),
      );
    });

    test('block removes the friendship and hides from suggestions', () async {
      await friends.block(mert, userId: ece);
      final o = await overview(ece);
      expect(o.friends.map((f) => f.profile.id), [selin]);
      // Zeynep now has one mutual friend (Selin); Mert is gone for good.
      expect(
        o.suggestions.firstWhere((s) => s.profile.id == zeynep).mutualFriends,
        1,
      );
      expect(o.suggestions.map((s) => s.profile.id), isNot(contains(mert)));
      expect(
        (await overview(mert)).suggestions.map((s) => s.profile.id),
        isNot(contains(ece)),
      );
      expect(await friends.searchUsers('ece', userId: mert), isEmpty);
    });

    test('user search: 2+ letters, limited fields, relation', () async {
      expect(await friends.searchUsers('a', userId: ece), isEmpty);
      final r = await friends.searchUsers('ay', userId: ece);
      expect(r.map((m) => m.profile.fullName), [
        'Ayşe Koç',
        'Mert Kaya',
        'Selin Aydın',
        'Zeynep Kaya',
      ]);
      expect(r[1].relation, Relation.friend);
      expect(r.first.relation, Relation.none);
    });

    test(
      'invite friends to my event as pending members (owner only)',
      () async {
        // Selin is already in the picnic.
        await expectLater(
          friends.inviteToEvent('event-1', [selin], userId: ece),
          throwsA(isA<AlreadyEventMember>()),
        );
        await friends.acceptRequest(berk, userId: ece);
        // Event 4 is Berk's: Ece can't invite there.
        await expectLater(
          friends.inviteToEvent('event-4', [mert], userId: ece),
          throwsA(isA<NotEventOwnerToInvite>()),
        );
        // Not a friend.
        await expectLater(
          friends.inviteToEvent('event-1', [zeynep], userId: ece),
          throwsA(isA<NotFriends>()),
        );
        final created = await events.createEvent(_draft(), userId: ece);
        await friends.inviteToEvent(created.id, [mert, berk], userId: ece);
        final members = events.membersOf(created.id);
        expect(members.map((m) => m.userId), [ece, mert, berk]);
        expect(members.skip(1).every((m) => m.rsvp == Rsvp.pending), isTrue);
      },
    );

    test('no invites to a finished event', () async {
      final created = await events.createEvent(_draft(), userId: ece);
      await events.setFinished(created.id, finished: true, userId: ece);
      await expectLater(
        friends.inviteToEvent(created.id, [mert], userId: ece),
        throwsA(isA<EventFinishedForInvite>()),
      );
      expect(events.membersOf(created.id).map((m) => m.userId), [ece]);
    });
  });

  group('FakeFriendRepository, step 8f', () {
    test('seed: Ece has the group "Piknik ekibi"; overview fields', () async {
      final o = await overview(ece);
      expect(o.groups.single.name, 'Piknik ekibi');
      expect(o.groups.single.memberIds, [mert, selin]);
      expect(o.blocked, isEmpty);
      expect(o.hiddenSuggestions, 0);
      final m = o.friend(mert)!;
      expect(m.favorite, isFalse);
      expect(m.lastSharedEventTitle, isNotNull);
    });

    test('favorites come first in the overview', () async {
      await friends.toggleFavorite(selin, userId: ece);
      final o = await overview(ece);
      expect(o.friends.map((f) => f.profile.id), [selin, mert]);
      expect(o.friends.first.favorite, isTrue);
    });

    test(
      'groups: create, rename, members, delete; limits as failures',
      () async {
        final g = await friends.createGroup('Kahve', [mert], userId: ece);
        await friends.renameGroup(g.id, 'Kahve ekibi', userId: ece);
        await friends.setGroupMembers(g.id, [mert, selin], userId: ece);
        var o = await overview(ece);
        expect(o.groups.map((x) => x.name), ['Kahve ekibi', 'Piknik ekibi']);
        expect(o.groups.first.memberIds, [mert, selin]);
        await expectLater(
          friends.createGroup('Yabancılar', [zeynep], userId: ece),
          throwsA(isA<GroupMemberNotFriend>()),
        );
        await friends.deleteGroup(g.id, userId: ece);
        o = await overview(ece);
        expect(o.groups, hasLength(1));
      },
    );

    test('add by friend code: specific failures, then a request', () async {
      expect(await friends.friendCode(userId: ece), FriendCode.forUser(ece));
      Future<void> fails(String code, Matcher failure) => expectLater(
        friends.sendRequestByCode(code, userId: ece),
        throwsA(failure),
      );
      await fails('kısa', isA<InvalidFriendCode>());
      await fails('AAAAAAAA', isA<FriendCodeNotFound>());
      await fails(FriendCode.forUser(ece), isA<OwnFriendCode>());
      await fails(FriendCode.forUser(mert), isA<AlreadyFriends>());
      await fails(FriendCode.forUser(can), isA<FriendshipExists>());
      await friends.block('user-9', userId: ece);
      await fails(FriendCode.forUser('user-9'), isA<FriendBlocked>());
      final p = await friends.sendRequestByCode(
        FriendCode.forUser(zeynep),
        userId: ece,
      );
      expect(p.id, zeynep);
      expect(
        social.graph.between(ece, zeynep)?.status,
        FriendshipStatus.pending,
      );
    });

    test('hide and restore suggestions', () async {
      await friends.hideSuggestion(zeynep, userId: ece);
      var o = await overview(ece);
      expect(o.suggestions.map((s) => s.profile.id), isNot(contains(zeynep)));
      expect(o.hiddenSuggestions, 1);
      await friends.restoreSuggestions(userId: ece);
      o = await overview(ece);
      expect(o.suggestions.first.profile.id, zeynep);
      expect(o.suggestions.first.mutualNames, ['Mert', 'Selin']);
    });

    test('blocked list and unblock (friendship stays gone)', () async {
      await friends.block(selin, userId: ece);
      var o = await overview(ece);
      expect(o.blocked.single.profile.id, selin);
      expect(o.groups.single.memberIds, [mert]);
      await friends.unblock(selin, userId: ece);
      o = await overview(ece);
      expect(o.blocked, isEmpty);
      expect(o.friend(selin), isNull);
    });

    test('invitable events: mine, unfinished, friend not a member', () async {
      final created = await events.createEvent(_draft(), userId: ece);
      final forMert = await friends.invitableEvents(mert, userId: ece);
      expect(forMert.map((e) => e.id), contains(created.id));
      expect(forMert.map((e) => e.id), isNot(contains('event-1')));
      for (final e in forMert) {
        expect(e.ownerId, ece);
        expect(e.isFinished(now), isFalse);
      }
      await friends.inviteToEvent(created.id, [mert], userId: ece);
      expect(
        (await friends.invitableEvents(mert, userId: ece)).map((e) => e.id),
        isNot(contains(created.id)),
      );
    });
  });
}

EventDraft _draft() =>
    EventDraft(title: 'Yeni buluşma', category: EventCategory.other);
