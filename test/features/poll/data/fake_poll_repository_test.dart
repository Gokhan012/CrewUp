import 'dart:math';

import 'package:etkinlik_organizatoru/features/auth/data/fake_user_store.dart';
import 'package:etkinlik_organizatoru/features/events/data/fake_event_repository.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_draft.dart';
import 'package:etkinlik_organizatoru/features/poll/data/fake_poll_repository.dart';
import 'package:etkinlik_organizatoru/features/poll/domain/poll.dart';
import 'package:etkinlik_organizatoru/features/poll/domain/poll_failure.dart';
import 'package:etkinlik_organizatoru/features/poll/domain/time_option.dart';
import 'package:flutter_test/flutter_test.dart';

const ece = 'user-1';
const mert = 'user-2';
const selin = 'user-3';

final now = DateTime(2026, 11, 23, 10);
final soon = DateTime(2026, 12, 5, 19);
final later = DateTime(2026, 12, 6, 19);

void main() {
  late FakeEventRepository events;
  late FakePollRepository poll;
  late Event event;

  setUp(() async {
    events = FakeEventRepository(
      users: FakeUserStore(),
      delay: Duration.zero,
      random: Random(1),
      clock: () => now,
      seed: false,
    );
    poll = FakePollRepository(
      events: events,
      delay: Duration.zero,
      seed: false,
    );
    event = await events.createEvent(
      EventDraft(title: 'Kamp', category: EventCategory.camp),
      userId: ece,
    );
    await events.joinByCode(event.inviteCode, userId: mert);
  });

  tearDown(() {
    poll.dispose();
    events.dispose();
  });

  Future<List<TimeVote>> votes() => poll.watchVotes(event.id).first;
  Future<Event> currentEvent() async =>
      (await events.watchEvent(event.id).first)!;

  group('options', () {
    test('owner adds options; they are listed oldest first', () async {
      final a = await poll.addOption(event.id, soon, userId: ece);
      final b = await poll.addOption(event.id, later, userId: ece);
      expect(a.createdBy, ece);
      expect(a.createdAt, now);
      expect(await poll.watchOptions(event.id).first, [a, b]);
    });

    test('non-owner can\'t add or delete', () async {
      await expectLater(
        poll.addOption(event.id, soon, userId: mert),
        throwsA(isA<PollOwnerOnly>()),
      );
      final option = await poll.addOption(event.id, soon, userId: ece);
      await expectLater(
        poll.deleteOption(option.id, userId: mert),
        throwsA(isA<PollOwnerOnly>()),
      );
    });

    test('validation: past, duplicate minute, 11th option', () async {
      await expectLater(
        poll.addOption(event.id, now, userId: ece),
        throwsA(
          isA<InvalidTimeOption>().having(
            (e) => e.reason,
            'reason',
            TimeOptionError.inPast,
          ),
        ),
      );
      await poll.addOption(event.id, soon, userId: ece);
      await expectLater(
        poll.addOption(
          event.id,
          soon.add(const Duration(seconds: 30)),
          userId: ece,
        ),
        throwsA(
          isA<InvalidTimeOption>().having(
            (e) => e.reason,
            'reason',
            TimeOptionError.duplicate,
          ),
        ),
      );
      for (var i = 1; i < PollRules.maxOptions; i++) {
        await poll.addOption(
          event.id,
          soon.add(Duration(days: i)),
          userId: ece,
        );
      }
      await expectLater(
        poll.addOption(
          event.id,
          soon.add(const Duration(days: 30)),
          userId: ece,
        ),
        throwsA(
          isA<InvalidTimeOption>().having(
            (e) => e.reason,
            'reason',
            TimeOptionError.tooMany,
          ),
        ),
      );
    });

    test('deleting an option deletes its votes', () async {
      final a = await poll.addOption(event.id, soon, userId: ece);
      final b = await poll.addOption(event.id, later, userId: ece);
      await poll.toggleVote(a.id, userId: mert);
      await poll.toggleVote(b.id, userId: mert);

      await poll.deleteOption(a.id, userId: ece);

      expect(await poll.watchOptions(event.id).first, [b]);
      expect((await votes()).map((v) => v.optionId), [b.id]);
    });
  });

  group('votes', () {
    late TimeOption option;
    setUp(
      () async => option = await poll.addOption(event.id, soon, userId: ece),
    );

    test('toggle twice removes the vote', () async {
      await poll.toggleVote(option.id, userId: mert);
      expect(await votes(), hasLength(1));
      expect((await votes()).single.userId, mert);

      await poll.toggleVote(option.id, userId: mert);
      expect(await votes(), isEmpty);
    });

    test('any member votes, owner included; non-members can\'t', () async {
      await poll.toggleVote(option.id, userId: ece);
      await poll.toggleVote(option.id, userId: mert);
      expect(await votes(), hasLength(2));

      await expectLater(
        poll.toggleVote(option.id, userId: selin),
        throwsA(isA<PollMembersOnly>()),
      );
    });
  });

  group('choice', () {
    late TimeOption option;
    setUp(
      () async => option = await poll.addOption(event.id, soon, userId: ece),
    );

    test('choose sets the event time; clear resets both fields', () async {
      await poll.chooseOption(event.id, option.id, userId: ece);
      var e = await currentEvent();
      expect(e.chosenOptionId, option.id);
      expect(e.chosenTime, soon);

      await poll.clearChoice(event.id, userId: ece);
      e = await currentEvent();
      expect(e.chosenOptionId, isNull);
      expect(e.chosenTime, isNull);
    });

    test('non-owner can\'t choose or clear', () async {
      await expectLater(
        poll.chooseOption(event.id, option.id, userId: mert),
        throwsA(isA<PollOwnerOnly>()),
      );
      await poll.chooseOption(event.id, option.id, userId: ece);
      await expectLater(
        poll.clearChoice(event.id, userId: mert),
        throwsA(isA<PollOwnerOnly>()),
      );
      expect((await currentEvent()).chosenOptionId, option.id);
    });

    test('closed poll: no adding, deleting, voting or re-choosing', () async {
      await poll.chooseOption(event.id, option.id, userId: ece);

      await expectLater(
        poll.addOption(event.id, later, userId: ece),
        throwsA(isA<PollClosed>()),
      );
      await expectLater(
        poll.deleteOption(option.id, userId: ece),
        throwsA(isA<PollClosed>()),
      );
      await expectLater(
        poll.toggleVote(option.id, userId: mert),
        throwsA(isA<PollClosed>()),
      );
      await expectLater(
        poll.chooseOption(event.id, option.id, userId: ece),
        throwsA(isA<PollClosed>()),
      );

      await poll.clearChoice(event.id, userId: ece);
      await poll.toggleVote(option.id, userId: mert);
      expect(await votes(), hasLength(1));
    });

    test('option of another event can\'t be chosen', () async {
      final other = await events.createEvent(
        EventDraft(title: 'Başka', category: EventCategory.other),
        userId: ece,
      );
      await expectLater(
        poll.chooseOption(other.id, option.id, userId: ece),
        throwsA(isA<PollItemNotFound>()),
      );
    });
  });

  group('seed', () {
    late FakeEventRepository seededEvents;
    late FakePollRepository seededPoll;
    setUp(() {
      seededEvents = FakeEventRepository(
        users: FakeUserStore(),
        delay: Duration.zero,
        clock: () => now,
      );
      seededPoll = FakePollRepository(
        events: seededEvents,
        delay: Duration.zero,
      );
    });

    test('closed polls match the event\'s chosen time', () async {
      for (final id in ['event-1', 'event-3', 'event-5']) {
        final e = seededEvents.findEvent(id)!;
        final options = await seededPoll.watchOptions(id).first;
        final chosen = options.singleWhere((o) => o.id == e.chosenOptionId);
        expect(chosen.startsAt, e.chosenTime, reason: id);
      }
    });

    test('open polls have 3-4 options and a tie for the lead', () async {
      for (final id in ['event-2', 'event-4']) {
        expect(seededEvents.findEvent(id)!.chosenOptionId, isNull);
        final ranked = rankOptions(
          await seededPoll.watchOptions(id).first,
          await seededPoll.watchVotes(id).first,
        );
        expect(ranked.length, inInclusiveRange(3, 4), reason: id);
        expect(ranked[0].voteCount, ranked[1].voteCount, reason: id);
        expect(
          ranked[0].option.startsAt.isBefore(ranked[1].option.startsAt),
          isTrue,
        );
      }
    });

    test('only members voted', () async {
      for (final id in [
        'event-1',
        'event-2',
        'event-3',
        'event-4',
        'event-5',
      ]) {
        for (final vote in await seededPoll.watchVotes(id).first) {
          expect(seededEvents.findMembership(id, vote.userId), isNotNull);
        }
      }
    });
  });
}
