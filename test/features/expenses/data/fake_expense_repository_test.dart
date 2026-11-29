import 'dart:math';

import 'package:etkinlik_organizatoru/core/money.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_user_store.dart';
import 'package:etkinlik_organizatoru/features/events/data/fake_event_repository.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_draft.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_failure.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_member.dart';
import 'package:etkinlik_organizatoru/features/expenses/data/fake_expense_repository.dart';
import 'package:etkinlik_organizatoru/features/expenses/domain/expense.dart';
import 'package:etkinlik_organizatoru/features/expenses/domain/expense_draft.dart';
import 'package:etkinlik_organizatoru/features/expenses/domain/expense_failure.dart';
import 'package:etkinlik_organizatoru/features/expenses/domain/settle_up.dart';
import 'package:flutter_test/flutter_test.dart';

const ece = 'user-1'; // owner
const mert = 'user-2'; // yes
const selin = 'user-3'; // no
const berk = 'user-4'; // not a member

final now = DateTime(2026, 11, 23, 10);

void main() {
  late FakeEventRepository events;
  late FakeExpenseRepository repo;
  late Event event;

  setUp(() async {
    events = FakeEventRepository(
      users: FakeUserStore(),
      delay: Duration.zero,
      random: Random(1),
      clock: () => now,
      seed: false,
    );
    repo = FakeExpenseRepository(
      events: events,
      delay: Duration.zero,
      seed: false,
    );
    event = await events.createEvent(
      EventDraft(title: 'Kamp', category: EventCategory.camp),
      userId: ece,
    );
    await events.joinByCode(event.inviteCode, userId: mert);
    await events.setRsvp(event.id, Rsvp.yes, userId: mert);
    await events.joinByCode(event.inviteCode, userId: selin);
    await events.setRsvp(event.id, Rsvp.no, userId: selin);
  });

  tearDown(() {
    repo.dispose();
    events.dispose();
  });

  ExpenseDraft equal(int lira, String payer, List<String> among) =>
      ExpenseDraft(
        title: 'Market',
        amount: Money.lira(lira),
        payerId: payer,
        splitType: SplitType.equal,
        participantIds: among,
      );

  Future<List<ExpenseWithShares>> expenses() =>
      repo.watchExpenses(event.id).first;
  Future<List<Settlement>> settlements() =>
      repo.watchSettlements(event.id).first;

  group('add', () {
    test('stores the expense with its shares', () async {
      final e = await repo.addExpense(
        event.id,
        equal(100, mert, [ece, mert, selin]),
        userId: mert,
      );
      expect(e.createdBy, mert);
      expect(e.createdAt, now);
      final stored = (await expenses()).single;
      expect(stored.expense, e);
      expect(stored.shares.map((s) => (s.userId, s.amount.kurus)), [
        (ece, 3334),
        (mert, 3333),
        (selin, 3333),
      ]);
      // A member who said "no" may still be a participant.
      expect(repo.balanceOf(event.id, selin), const Money(-3333));
    });

    test('members with rsvp "no" can\'t add; the owner can', () async {
      await expectLater(
        repo.addExpense(event.id, equal(100, selin, [selin]), userId: selin),
        throwsA(isA<ExpenseDeclinedMember>()),
      );
      await events.setRsvp(event.id, Rsvp.no, userId: ece);
      await repo.addExpense(event.id, equal(100, ece, [ece]), userId: ece);
      expect(await expenses(), hasLength(1));
    });

    test('non-members can\'t add, be payer or participant', () async {
      await expectLater(
        repo.addExpense(event.id, equal(100, berk, [berk]), userId: berk),
        throwsA(isA<ExpenseMembersOnly>()),
      );
      await expectLater(
        repo.addExpense(event.id, equal(100, berk, [ece]), userId: ece),
        throwsA(
          isA<InvalidExpenseInput>().having((e) => e.errors, 'errors', [
            ExpenseFieldError.payerNotMember,
          ]),
        ),
      );
      await expectLater(
        repo.addExpense(event.id, equal(100, ece, [ece, berk]), userId: ece),
        throwsA(isA<InvalidExpenseInput>()),
      );
    });

    test('custom shares must sum to the amount', () async {
      final bad = ExpenseDraft(
        title: 'Benzin',
        amount: const Money.lira(100),
        payerId: ece,
        splitType: SplitType.custom,
        participantIds: [ece, mert],
        customShares: {ece: const Money.lira(50), mert: const Money.lira(49)},
      );
      await expectLater(
        repo.addExpense(event.id, bad, userId: ece),
        throwsA(isA<InvalidExpenseInput>()),
      );
    });

    test('newest first', () async {
      final a = await repo.addExpense(
        event.id,
        equal(1, ece, [ece]),
        userId: ece,
      );
      final b = await repo.addExpense(
        event.id,
        equal(2, ece, [ece]),
        userId: ece,
      );
      expect((await expenses()).map((e) => e.expense.id), [b.id, a.id]);
    });
  });

  group('edit and delete', () {
    late Expense expense;
    setUp(
      () async => expense = await repo.addExpense(
        event.id,
        equal(90, ece, [ece, mert]),
        userId: ece,
      ),
    );

    test('creator edits; shares are replaced', () async {
      await repo.updateExpense(
        expense.id,
        equal(90, mert, [ece, mert, selin]),
        userId: ece,
      );
      final stored = (await expenses()).single;
      expect(stored.expense.payerId, mert);
      expect(stored.expense.createdBy, ece);
      expect(stored.shares, hasLength(3));
      expect(
        stored.shares.every((s) => s.amount == const Money.lira(30)),
        isTrue,
      );
    });

    test('only the creator edits or deletes (not even the owner)', () async {
      final mine = await repo.addExpense(
        event.id,
        equal(10, mert, [mert]),
        userId: mert,
      );
      await expectLater(
        repo.updateExpense(expense.id, equal(1, mert, [mert]), userId: mert),
        throwsA(isA<ExpenseCreatorOnly>()),
      );
      await expectLater(
        repo.deleteExpense(mine.id, userId: ece),
        throwsA(isA<ExpenseCreatorOnly>()),
      );
    });

    test('delete removes the shares', () async {
      await repo.deleteExpense(expense.id, userId: ece);
      expect(await expenses(), isEmpty);
      expect(repo.balanceOf(event.id, mert), Money.zero);
    });
  });

  group('settlements', () {
    setUp(
      () =>
          repo.addExpense(event.id, equal(100, ece, [ece, mert]), userId: ece),
    );

    test('payer or receiver records it; balances move', () async {
      await repo.addSettlement(
        event.id,
        fromUserId: mert,
        toUserId: ece,
        amount: const Money.lira(20),
        userId: mert,
      );
      await repo.addSettlement(
        event.id,
        fromUserId: mert,
        toUserId: ece,
        amount: const Money.lira(30),
        userId: ece,
      );
      expect(await settlements(), hasLength(2));
      expect(repo.balanceOf(event.id, mert), Money.zero);
      expect(repo.balanceOf(event.id, ece), Money.zero);
    });

    test('someone else can\'t record it', () async {
      await expectLater(
        repo.addSettlement(
          event.id,
          fromUserId: mert,
          toUserId: ece,
          amount: const Money.lira(20),
          userId: selin,
        ),
        throwsA(isA<SettlementPartiesOnly>()),
      );
    });

    test('both must be members; amount > 0; two different people', () async {
      await expectLater(
        repo.addSettlement(
          event.id,
          fromUserId: berk,
          toUserId: ece,
          amount: const Money.lira(20),
          userId: ece,
        ),
        throwsA(isA<ExpenseMembersOnly>()),
      );
      for (final amount in [Money.zero, const Money(-1)]) {
        await expectLater(
          repo.addSettlement(
            event.id,
            fromUserId: mert,
            toUserId: ece,
            amount: amount,
            userId: mert,
          ),
          throwsA(isA<InvalidSettlement>()),
        );
      }
      await expectLater(
        repo.addSettlement(
          event.id,
          fromUserId: mert,
          toUserId: mert,
          amount: const Money.lira(1),
          userId: mert,
        ),
        throwsA(isA<InvalidSettlement>()),
      );
    });

    test('only its creator deletes it', () async {
      final s = await repo.addSettlement(
        event.id,
        fromUserId: mert,
        toUserId: ece,
        amount: const Money.lira(50),
        userId: mert,
      );
      await expectLater(
        repo.deleteSettlement(s.id, userId: ece),
        throwsA(isA<SettlementCreatorOnly>()),
      );
      await repo.deleteSettlement(s.id, userId: mert);
      expect(await settlements(), isEmpty);
    });
  });

  group('leaving the event', () {
    test('blocked while the balance is not zero, allowed at zero', () async {
      await repo.addExpense(
        event.id,
        equal(100, ece, [ece, mert]),
        userId: ece,
      );
      await expectLater(
        events.leaveEvent(event.id, userId: mert),
        throwsA(isA<LeaveWithOpenBalance>()),
      );
      expect(events.findMembership(event.id, mert), isNotNull);

      await repo.addSettlement(
        event.id,
        fromUserId: mert,
        toUserId: ece,
        amount: const Money.lira(50),
        userId: mert,
      );
      await events.leaveEvent(event.id, userId: mert);
      expect(events.findMembership(event.id, mert), isNull);
    });

    test('a creditor can\'t leave either', () async {
      await repo.addExpense(
        event.id,
        equal(100, mert, [ece, mert]),
        userId: mert,
      );
      await expectLater(
        events.leaveEvent(event.id, userId: mert),
        throwsA(isA<LeaveWithOpenBalance>()),
      );
    });

    test('members without expenses leave freely', () async {
      await repo.addExpense(event.id, equal(100, ece, [ece]), userId: ece);
      await events.leaveEvent(event.id, userId: mert);
    });
  });

  group('seed', () {
    late FakeEventRepository seededEvents;
    late FakeExpenseRepository seeded;
    setUp(() {
      seededEvents = FakeEventRepository(
        users: FakeUserStore(),
        delay: Duration.zero,
        clock: () => now,
      );
      seeded = FakeExpenseRepository(
        events: seededEvents,
        delay: Duration.zero,
      );
    });

    Future<Map<String, Money>> balances(String eventId) async =>
        computeBalances(
          memberIds: [
            for (final m in seededEvents.membersOf(eventId)) m.userId,
          ],
          expenses: await seeded.watchExpenses(eventId).first,
          settlements: await seeded.watchSettlements(eventId).first,
        );

    test(
      'Belgrad Ormanı Pikniği matches the numbers in the seed comment',
      () async {
        final list = await seeded.watchExpenses('event-1').first;
        expect(list, hasLength(4));
        expect(list.map((e) => e.expense.payerId).toSet(), {
          ece,
          mert,
          selin,
          berk,
        });
        expect(
          list.where((e) => e.expense.splitType == SplitType.custom),
          hasLength(1),
        );
        expect(list.where((e) => e.shares.length < 4), isNotEmpty);
        expect(await seeded.watchSettlements('event-1').first, hasLength(1));

        final b = await balances('event-1');
        expect(b, {
          ece: const Money(36166),
          mert: const Money(-14833),
          selin: const Money(-15833),
          berk: const Money(-5500),
        });
        expect(simplifyDebts(b), [
          const Transfer(selin, ece, Money(15833)),
          const Transfer(mert, ece, Money(14833)),
          const Transfer(berk, ece, Money(5500)),
        ]);
      },
    );

    test('Doğum Günü has 2 expenses; Ev Partisi is fully settled', () async {
      expect(await seeded.watchExpenses('event-3').first, hasLength(2));
      expect(await balances('event-3'), {
        ece: const Money.lira(-175),
        mert: Money.zero,
        selin: const Money.lira(575),
        berk: const Money.lira(-400),
      });
      final party = await balances('event-5');
      expect(party.values.every((m) => m.isZero), isTrue);
      expect(await seeded.watchExpenses('event-5').first, isNotEmpty);
    });

    test('Abant Kampı and Film Gecesi have none', () async {
      expect(await seeded.watchExpenses('event-2').first, isEmpty);
      expect(await seeded.watchExpenses('event-4').first, isEmpty);
    });

    test('seeded shares are consistent', () async {
      for (final id in ['event-1', 'event-3', 'event-5']) {
        final members = {for (final m in seededEvents.membersOf(id)) m.userId};
        for (final e in await seeded.watchExpenses(id).first) {
          final sum = e.shares.fold(Money.zero, (a, s) => a + s.amount);
          expect(sum, e.expense.amount, reason: e.expense.title);
          expect(members, contains(e.expense.payerId));
          for (final s in e.shares) {
            expect(members, contains(s.userId));
          }
        }
      }
    });
  });

  group('ExpenseNotFound', () {
    test('an unknown event, expense or settlement', () async {
      await expectLater(
        repo.addExpense('no-such-event', equal(90, ece, [ece]), userId: ece),
        throwsA(isA<ExpenseNotFound>()),
      );
      await expectLater(
        repo.updateExpense(
          'no-such-expense',
          equal(90, ece, [ece]),
          userId: ece,
        ),
        throwsA(isA<ExpenseNotFound>()),
      );
      await expectLater(
        repo.deleteExpense('no-such-expense', userId: ece),
        throwsA(isA<ExpenseNotFound>()),
      );
      await expectLater(
        repo.deleteSettlement('no-such-settlement', userId: ece),
        throwsA(isA<ExpenseNotFound>()),
      );
    });

    test('an expense deleted in the meantime', () async {
      final expense = await repo.addExpense(
        event.id,
        equal(90, ece, [ece, mert]),
        userId: ece,
      );
      await repo.deleteExpense(expense.id, userId: ece);
      await expectLater(
        repo.updateExpense(expense.id, equal(60, ece, [ece]), userId: ece),
        throwsA(isA<ExpenseNotFound>()),
      );
    });
  });
}
