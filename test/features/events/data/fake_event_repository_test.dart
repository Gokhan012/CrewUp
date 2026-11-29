import 'dart:math';

import 'package:etkinlik_organizatoru/features/auth/data/fake_user_store.dart';
import 'package:etkinlik_organizatoru/features/events/data/fake_event_repository.dart';
import 'package:etkinlik_organizatoru/features/events/data/fake_event_seed.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_draft.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_failure.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_member.dart';
import 'package:etkinlik_organizatoru/features/events/domain/invite_code.dart';
import 'package:flutter_test/flutter_test.dart';

const ece = 'user-1';
const mert = 'user-2';
const selin = 'user-3';
const berk = 'user-4';

void main() {
  late FakeEventRepository repo;

  FakeEventRepository create({bool seed = false}) => FakeEventRepository(
    users: FakeUserStore(),
    delay: Duration.zero,
    random: Random(1),
    seed: seed,
  );

  EventDraft draft([String title = 'Hafta Sonu Pikniği']) =>
      EventDraft(title: title, category: EventCategory.picnic);

  setUp(() => repo = create());
  tearDown(() => repo.dispose());

  group('createEvent', () {
    test('creator becomes owner with rsvp yes and a valid code', () async {
      final event = await repo.createEvent(draft(), userId: ece);

      expect(event.ownerId, ece);
      expect(event.status, EventStatus.planned);
      expect(event.chosenTime, isNull);
      expect(InviteCode.isValid(event.inviteCode), isTrue);
      final members = await repo.watchMembers(event.id).first;
      expect(members, hasLength(1));
      expect(members.single.userId, ece);
      expect(members.single.role, MemberRole.owner);
      expect(members.single.rsvp, Rsvp.yes);
    });

    test('codes are unique', () async {
      final codes = <String>{};
      for (var i = 0; i < 50; i++) {
        codes.add((await repo.createEvent(draft(), userId: ece)).inviteCode);
      }
      expect(codes, hasLength(50));
    });

    test('invalid input fails', () async {
      await expectLater(
        repo.createEvent(draft('ab'), userId: ece),
        throwsA(
          isA<InvalidEventInput>().having((e) => e.errors, 'errors', [
            EventFieldError.titleTooShort,
          ]),
        ),
      );
    });
  });

  group('update and delete', () {
    late Event event;
    setUp(() async {
      event = await repo.createEvent(draft(), userId: ece);
      await repo.joinByCode(event.inviteCode, userId: mert);
    });

    test('owner can update', () async {
      final updated = await repo.updateEvent(
        event.id,
        EventDraft(
          title: 'Yeni Ad',
          location: 'Moda',
          category: EventCategory.camp,
        ),
        userId: ece,
      );
      expect(updated.title, 'Yeni Ad');
      expect(updated.location, 'Moda');
      expect(updated.category, EventCategory.camp);
      expect(updated.inviteCode, event.inviteCode);
      expect(await repo.watchEvent(event.id).first, updated);
    });

    test('a member who is not the owner can\'t update or delete', () async {
      await expectLater(
        repo.updateEvent(event.id, draft('Benim'), userId: mert),
        throwsA(isA<NotEventOwner>()),
      );
      await expectLater(
        repo.deleteEvent(event.id, userId: mert),
        throwsA(isA<NotEventOwner>()),
      );
      expect((await repo.watchEvent(event.id).first)!.title, event.title);
    });

    test('owner deletes the event and its members', () async {
      await repo.deleteEvent(event.id, userId: ece);
      expect(await repo.watchEvent(event.id).first, isNull);
      expect(await repo.watchMembers(event.id).first, isEmpty);
      expect(await repo.watchMyEvents(mert).first, isEmpty);
    });

    test('unknown event fails with EventNotFound', () async {
      await expectLater(
        repo.deleteEvent('yok', userId: ece),
        throwsA(isA<EventNotFound>()),
      );
    });
  });

  group('finish and reopen', () {
    test('owner marks finished and reopens; others cannot', () async {
      final event = await repo.createEvent(draft(), userId: ece);
      await repo.joinByCode(event.inviteCode, userId: mert);

      await expectLater(
        repo.setFinished(event.id, finished: true, userId: mert),
        throwsA(isA<NotEventOwner>()),
      );
      var updated = await repo.setFinished(
        event.id,
        finished: true,
        userId: ece,
      );
      expect(updated.status, EventStatus.finished);
      expect(
        (await repo.watchEvent(event.id).first)!.status,
        EventStatus.finished,
      );

      updated = await repo.setFinished(event.id, finished: false, userId: ece);
      expect(updated.status, EventStatus.planned);
    });
  });

  group('join, rsvp and leave', () {
    late Event event;
    setUp(() async => event = await repo.createEvent(draft(), userId: ece));

    test(
      'new member starts with rsvp pending; code is case-insensitive',
      () async {
        final member = await repo.joinByCode(
          ' ${event.inviteCode.toLowerCase()} ',
          userId: mert,
        );
        expect(member.role, MemberRole.member);
        expect(member.rsvp, Rsvp.pending);
        expect(await repo.watchMembers(event.id).first, hasLength(2));
      },
    );

    test('joining again returns the existing membership', () async {
      final first = await repo.joinByCode(event.inviteCode, userId: mert);
      await repo.setRsvp(event.id, Rsvp.yes, userId: mert);
      final again = await repo.joinByCode(event.inviteCode, userId: mert);
      expect(again.joinedAt, first.joinedAt);
      expect(again.rsvp, Rsvp.yes);
      expect(await repo.watchMembers(event.id).first, hasLength(2));

      final owner = await repo.joinByCode(event.inviteCode, userId: ece);
      expect(owner.role, MemberRole.owner);
    });

    test('unknown code fails with EventNotFound', () async {
      await expectLater(
        repo.joinByCode('ZZZZZZ', userId: mert),
        throwsA(isA<EventNotFound>()),
      );
      await expectLater(
        repo.findByInviteCode('ZZZZZZ'),
        throwsA(isA<EventNotFound>()),
      );
    });

    test('malformed code fails with InvalidInviteCode', () async {
      await expectLater(
        repo.joinByCode('ABC', userId: mert),
        throwsA(isA<InvalidInviteCode>()),
      );
    });

    test('preview shows title, category, owner and member count', () async {
      await repo.joinByCode(event.inviteCode, userId: mert);
      final preview = await repo.findByInviteCode(event.inviteCode);
      expect(preview.eventId, event.id);
      expect(preview.title, event.title);
      expect(preview.category, EventCategory.picnic);
      expect(preview.ownerName, 'Ece Yıldız');
      expect(preview.memberCount, 2);
    });

    test('setRsvp updates the answer; non-members are rejected', () async {
      await repo.joinByCode(event.inviteCode, userId: mert);
      await repo.setRsvp(event.id, Rsvp.maybe, userId: mert);
      final mine = await repo.watchMyEvents(mert).first;
      expect(mine.single.membership.rsvp, Rsvp.maybe);

      await expectLater(
        repo.setRsvp(event.id, Rsvp.yes, userId: selin),
        throwsA(isA<NotEventMember>()),
      );
    });

    test('member can leave, the owner can\'t', () async {
      await repo.joinByCode(event.inviteCode, userId: mert);
      await repo.leaveEvent(event.id, userId: mert);
      expect(await repo.watchMyEvents(mert).first, isEmpty);

      await expectLater(
        repo.leaveEvent(event.id, userId: ece),
        throwsA(isA<OwnerCannotLeave>()),
      );
      await expectLater(
        repo.leaveEvent(event.id, userId: mert),
        throwsA(isA<NotEventMember>()),
      );
    });

    test('watchMyEvents emits live updates', () async {
      final emissions = <List<MyEvent>>[];
      final sub = repo.watchMyEvents(mert).listen(emissions.add);
      await pumpEventQueue();
      await repo.joinByCode(event.inviteCode, userId: mert);
      await repo.setRsvp(event.id, Rsvp.yes, userId: mert);
      await pumpEventQueue();
      await sub.cancel();

      expect(emissions.first, isEmpty);
      expect(emissions.last.single.membership.rsvp, Rsvp.yes);
    });
  });

  group('seed', () {
    final seed = fakeSeedEvents(DateTime(2026, 11, 23, 10));

    test('codes are valid and unique', () {
      final codes = seed.events.map((e) => e.inviteCode).toList();
      expect(codes.every(InviteCode.isValid), isTrue);
      expect(codes.toSet(), hasLength(codes.length));
    });

    test('every event has exactly its owner as owner member', () {
      for (final event in seed.events) {
        final owners = seed.members.where(
          (m) => m.eventId == event.id && m.isOwner,
        );
        expect(owners.single.userId, event.ownerId, reason: event.id);
      }
    });

    test('each user owns one, said yes to one and has a pending invite', () {
      for (final user in [ece, mert, selin, berk]) {
        final mine = seed.members.where((m) => m.userId == user);
        expect(mine.where((m) => m.isOwner), isNotEmpty, reason: user);
        expect(
          mine.where((m) => !m.isOwner && m.rsvp == Rsvp.yes),
          isNotEmpty,
          reason: user,
        );
        expect(mine.where((m) => m.rsvp == Rsvp.pending), isNotEmpty);
      }
    });

    test('repository loads the seed', () async {
      final seeded = create(seed: true);
      expect(await seeded.watchMyEvents(ece).first, hasLength(5));
      seeded.dispose();
    });
  });
}
