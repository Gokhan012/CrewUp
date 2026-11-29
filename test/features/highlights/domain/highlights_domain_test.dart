import 'package:etkinlik_organizatoru/core/money.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_member.dart';
import 'package:etkinlik_organizatoru/features/expenses/domain/expense.dart';
import 'package:etkinlik_organizatoru/features/expenses/domain/settle_up.dart';
import 'package:etkinlik_organizatoru/features/highlights/domain/calendar.dart';
import 'package:etkinlik_organizatoru/features/highlights/domain/my_balances.dart';
import 'package:etkinlik_organizatoru/features/highlights/domain/my_memories.dart';
import 'package:etkinlik_organizatoru/features/highlights/domain/my_tasks.dart';
import 'package:etkinlik_organizatoru/features/highlights/domain/pending_polls.dart';
import 'package:etkinlik_organizatoru/features/highlights/presentation/highlights_strings.dart';
import 'package:etkinlik_organizatoru/features/poll/domain/time_option.dart';
import 'package:etkinlik_organizatoru/features/tasks/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// The injected clock: Monday 23 November 2026, 10:00.
final _now = DateTime(2026, 11, 23, 10);
const _me = 'me';

MyEvent _event(
  String id, {
  DateTime? at,
  Rsvp rsvp = Rsvp.yes,
  EventStatus status = EventStatus.planned,
  DateTime? finishedAt,
}) => MyEvent(
  Event(
    id: id,
    ownerId: 'owner',
    title: id,
    category: EventCategory.other,
    inviteCode: 'ABC123',
    createdAt: _now.subtract(const Duration(days: 30)),
    chosenOptionId: at == null ? null : 'o-$id',
    chosenTime: at,
    status: status,
    finishedAt: finishedAt,
  ),
  EventMember(
    eventId: id,
    userId: _me,
    role: MemberRole.member,
    rsvp: rsvp,
    joinedAt: _now,
  ),
);

Task _task(String id, String eventId, String? assignee, {bool done = false}) =>
    Task(
      id: id,
      eventId: eventId,
      title: id,
      category: TaskCategory.other,
      createdBy: 'owner',
      assigneeId: assignee,
      done: done,
      createdAt: _now,
    );

ExpenseWithShares _expense(String eventId, String payer, Map<String, int> s) {
  final total = s.values.fold(0, (a, b) => a + b);
  final id = '$eventId-$payer-$total';
  return ExpenseWithShares(
    Expense(
      id: id,
      eventId: eventId,
      title: id,
      amount: Money(total),
      payerId: payer,
      splitType: SplitType.custom,
      createdBy: payer,
      createdAt: _now,
    ),
    [
      for (final e in s.entries)
        ExpenseShare(expenseId: id, userId: e.key, amount: Money(e.value)),
    ],
  );
}

void main() {
  setUpAll(() => initializeDateFormatting('tr_TR'));

  group('calendar', () {
    test('groups my events by the day of their chosen time', () {
      final byDay = eventsByDay([
        _event('evening', at: DateTime(2026, 11, 27, 20)),
        _event('morning', at: DateTime(2026, 11, 27, 9, 30)),
        _event('next', at: DateTime(2026, 12, 1, 0, 5)),
        _event('declined', at: DateTime(2026, 11, 27, 12), rsvp: Rsvp.no),
        _event('voting'),
      ]);
      expect(byDay.keys, [DateTime(2026, 11, 27), DateTime(2026, 12, 1)]);
      expect(
        [for (final e in byDay[DateTime(2026, 11, 27)]!) e.event.id],
        ['morning', 'evening'],
      );
    });

    test('events being voted: planned, no time, not declined', () {
      final voted = eventsBeingVoted([
        _event('timed', at: DateTime(2026, 11, 27, 20)),
        _event('open'),
        _event('pending invite', rsvp: Rsvp.pending),
        _event('declined', rsvp: Rsvp.no),
        _event('finished', status: EventStatus.finished, finishedAt: _now),
      ], _now);
      expect([for (final e in voted) e.event.id], ['open', 'pending invite']);
    });

    test('November 2026 starts on a Sunday: Monday-first weeks', () {
      final weeks = monthGrid(DateTime(2026, 11));
      expect(weeks.length, 6);
      expect(weeks.first.sublist(0, 6), everyElement(isNull));
      expect(weeks.first.last, DateTime(2026, 11, 1));
      // The clock's day is a Monday, the first cell of its week.
      expect(weeks[4].first, dayOf(_now));
      expect(weeks.last.first, DateTime(2026, 11, 30));
      expect(weeks.last.skip(1), everyElement(isNull));
    });

    test('Turkish month and day labels', () {
      expect(HighlightsStrings.month(_now), 'Kasım 2026');
      expect(HighlightsStrings.day(_now), '23 Kasım, Pazartesi');
      expect(HighlightsStrings.month(DateTime(2027, 2)), 'Şubat 2027');
    });
  });

  test('my tasks: only mine, by event, open work first', () {
    final groups = myTasksByEvent(
      events: [
        _event('later', at: DateTime(2026, 12, 5, 10)),
        _event('sooner', at: DateTime(2026, 11, 25, 10)),
        _event('none', at: DateTime(2026, 11, 24, 10)),
        _event('all done', at: DateTime(2026, 11, 1, 10)),
      ],
      tasksByEvent: {
        'later': [_task('l1', 'later', _me)],
        'sooner': [
          _task('s1', 'sooner', _me, done: true),
          _task('s2', 'sooner', 'other'),
          _task('s3', 'sooner', _me),
          _task('s4', 'sooner', null),
        ],
        'none': [_task('n1', 'none', 'other')],
        'all done': [_task('d1', 'all done', _me, done: true)],
      },
      userId: _me,
    );
    // Open work first, even though 'all done' was earlier.
    expect(
      [for (final g in groups) g.event.id],
      ['sooner', 'later', 'all done'],
    );
    expect([for (final t in groups.first.tasks) t.id], ['s3', 's1']);
    expect(groups.first.openCount, 1);
  });

  test('cross-event balances use the event rules and add up', () {
    final events = [_event('a'), _event('b'), _event('c'), _event('d')];
    final result = myBalances(
      events: events,
      moneyByEvent: {
        // I paid 300 for three: I get 200 back.
        'a': EventMoney(
          memberIds: [_me, 'x', 'y'],
          expenses: [
            _expense('a', _me, {_me: 100, 'x': 100, 'y': 100}),
          ],
          settlements: const [],
        ),
        // x paid 500 for x and me: I owe 250, minus 50 already paid.
        'b': EventMoney(
          memberIds: [_me, 'x'],
          expenses: [
            _expense('b', 'x', {_me: 250, 'x': 250}),
          ],
          settlements: [
            Settlement(
              id: 's',
              eventId: 'b',
              fromUserId: _me,
              toUserId: 'x',
              amount: const Money(50),
              createdBy: _me,
              createdAt: _now,
            ),
          ],
        ),
        // Others only: I'm settled and left out.
        'c': EventMoney(
          memberIds: [_me, 'x', 'y'],
          expenses: [
            _expense('c', 'x', {'y': 70}),
          ],
          settlements: const [],
        ),
        // 'd' has no money data (e.g. a pending invite): left out.
      },
      userId: _me,
    );
    expect([for (final e in result.events) e.event.id], ['a', 'b']);
    final a = result.events[0];
    final b = result.events[1];
    expect(a.balance, const Money(200));
    expect(a.paysMe, [
      const Transfer('x', _me, Money(100)),
      const Transfer('y', _me, Money(100)),
    ]);
    expect(a.iPay, isEmpty);
    expect(b.balance, const Money(-200));
    expect(b.iPay, [const Transfer(_me, 'x', Money(200))]);
    expect(result.owedToMe, const Money(200));
    expect(result.iOwe, const Money(200));
    expect(result.net, Money.zero);
    expect(result.net, result.owedToMe - result.iOwe);
  });

  group('pending polls', () {
    TimeOption option(String id, String eventId) => TimeOption(
      id: id,
      eventId: eventId,
      startsAt: DateTime(2026, 12, 1, 10),
      createdBy: 'owner',
      createdAt: _now,
    );
    TimeVote vote(String optionId, String userId) =>
        TimeVote(optionId: optionId, userId: userId, createdAt: _now);

    test('open polls without my vote', () {
      final polls = pendingPolls(
        events: [
          _event('waiting'),
          _event('voted'),
          _event('no options'),
          _event('closed', at: DateTime(2026, 12, 1, 10)),
          _event('declined', rsvp: Rsvp.no),
        ],
        pollsByEvent: {
          'waiting': (
            [option('w1', 'waiting'), option('w2', 'waiting')],
            [vote('w1', 'other')],
          ),
          'voted': ([option('v1', 'voted')], [vote('v1', _me)]),
          'no options': (const [], const []),
        },
        userId: _me,
        now: _now,
      );
      expect([for (final p in polls) p.event.id], ['waiting']);
      expect(polls.single.optionCount, 2);
    });
  });

  test('memories: finished events I took part in, newest first', () {
    final events = finishedEvents([
      _event(
        'old',
        status: EventStatus.finished,
        finishedAt: _now.subtract(const Duration(days: 10)),
      ),
      _event('by time', at: _now.subtract(const Duration(days: 3))),
      _event('planned', at: _now.add(const Duration(days: 3))),
      _event(
        'declined',
        status: EventStatus.finished,
        finishedAt: _now,
        rsvp: Rsvp.no,
      ),
    ], _now);
    expect([for (final e in events) e.id], ['by time', 'old']);
  });
}
