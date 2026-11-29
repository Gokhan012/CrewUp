import 'dart:async';

import '../../../core/watch_changes.dart';
import '../../../core/money.dart';
import '../../events/data/fake_event_repository.dart';
import '../../events/domain/event.dart';
import '../../events/domain/event_failure.dart';
import '../../events/domain/event_member.dart';
import '../../notifications/domain/app_notification.dart';
import '../../notifications/domain/notification_recipients.dart';
import '../domain/expense.dart';
import '../domain/expense_draft.dart';
import '../domain/expense_failure.dart';
import '../domain/settle_up.dart';
import 'expense_repository.dart';
import 'fake_expense_seed.dart';

/// In-memory [ExpenseRepository] that enforces the same rules as the
/// backend. Reads events, memberships and the clock from [events], and
/// blocks leaving an event with a non-zero balance.
class FakeExpenseRepository implements ExpenseRepository {
  FakeExpenseRepository({
    required this.events,
    this.delay = const Duration(milliseconds: 300),
    bool seed = true,
  }) {
    if (seed) {
      final data = fakeSeedExpenses(events.findEvent);
      _expenses.addAll(data.expenses);
      _shares.addAll(data.shares);
      _settlements.addAll(data.settlements);
    }
    events.addLeaveGuard((eventId, userId) {
      if (!balanceOf(eventId, userId).isZero) {
        throw const LeaveWithOpenBalance();
      }
    });
  }

  final FakeEventRepository events;

  /// Artificial latency on every write, so loading states are visible.
  final Duration delay;

  final List<Expense> _expenses = [];
  final List<ExpenseShare> _shares = [];
  final List<Settlement> _settlements = [];
  final _changes = StreamController<void>.broadcast();
  int _nextId = 1;

  /// The user's balance in the event (backend: a view / SQL function).
  Money balanceOf(String eventId, String userId) => computeBalances(
    memberIds: [userId],
    expenses: _withShares(eventId),
    settlements: _settlementsOf(eventId),
  )[userId]!;

  @override
  Stream<List<ExpenseWithShares>> watchExpenses(String eventId) =>
      _watch(() => _withShares(eventId));

  @override
  Stream<List<Settlement>> watchSettlements(String eventId) =>
      _watch(() => _settlementsOf(eventId));

  @override
  Future<Expense> addExpense(
    String eventId,
    ExpenseDraft draft, {
    required String userId,
  }) async {
    await Future<void>.delayed(delay);
    final member = _member(eventId, userId);
    if (member.rsvp == Rsvp.no && !member.isOwner) {
      throw const ExpenseDeclinedMember();
    }
    _validate(eventId, draft);
    final expense = Expense(
      id: 'new-expense-${_nextId++}',
      eventId: eventId,
      title: draft.title,
      amount: draft.amount,
      payerId: draft.payerId,
      splitType: draft.splitType,
      createdBy: userId,
      createdAt: events.now(),
      note: draft.note,
    );
    _expenses.add(expense);
    _setShares(expense.id, draft);
    _notify();
    events.notify(
      NotificationType.expenseAdded,
      eventId,
      userId,
      NotificationRecipients.expenseAdded(
        events.membersOf(eventId),
        userId,
        shareUserIds: draft.participantIds,
      ),
      {
        NotificationParams.amount: draft.amount.kurus,
        NotificationParams.expenseTitle: draft.title,
      },
    );
    return expense;
  }

  @override
  Future<Expense> updateExpense(
    String expenseId,
    ExpenseDraft draft, {
    required String userId,
  }) async {
    await Future<void>.delayed(delay);
    final old = _ownExpense(expenseId, userId);
    _validate(old.eventId, draft);
    final updated = Expense(
      id: old.id,
      eventId: old.eventId,
      title: draft.title,
      amount: draft.amount,
      payerId: draft.payerId,
      splitType: draft.splitType,
      createdBy: old.createdBy,
      createdAt: old.createdAt,
      note: draft.note,
    );
    _expenses[_expenses.indexOf(old)] = updated;
    _setShares(old.id, draft);
    _notify();
    return updated;
  }

  @override
  Future<void> deleteExpense(String expenseId, {required String userId}) async {
    await Future<void>.delayed(delay);
    final expense = _ownExpense(expenseId, userId);
    _expenses.remove(expense);
    _shares.removeWhere((s) => s.expenseId == expense.id);
    _notify();
  }

  @override
  Future<Settlement> addSettlement(
    String eventId, {
    required String fromUserId,
    required String toUserId,
    required Money amount,
    required String userId,
  }) async {
    await Future<void>.delayed(delay);
    _event(eventId);
    if (userId != fromUserId && userId != toUserId) {
      throw const SettlementPartiesOnly();
    }
    _member(eventId, fromUserId);
    _member(eventId, toUserId);
    if (fromUserId == toUserId || amount.kurus <= 0) {
      throw const InvalidSettlement();
    }
    final settlement = Settlement(
      id: 'new-settlement-${_nextId++}',
      eventId: eventId,
      fromUserId: fromUserId,
      toUserId: toUserId,
      amount: amount,
      createdBy: userId,
      createdAt: events.now(),
    );
    _settlements.add(settlement);
    _notify();
    events.notify(
      NotificationType.settlementRecorded,
      eventId,
      userId,
      NotificationRecipients.settlementRecorded(
        events.membersOf(eventId),
        userId,
        fromUserId: fromUserId,
        toUserId: toUserId,
      ),
      {
        NotificationParams.amount: amount.kurus,
        NotificationParams.fromUserId: fromUserId,
        NotificationParams.toUserId: toUserId,
      },
    );
    return settlement;
  }

  @override
  Future<void> deleteSettlement(
    String settlementId, {
    required String userId,
  }) async {
    await Future<void>.delayed(delay);
    final settlement =
        _settlements.where((s) => s.id == settlementId).firstOrNull ??
        (throw const ExpenseNotFound());
    if (settlement.createdBy != userId) throw const SettlementCreatorOnly();
    _settlements.remove(settlement);
    _notify();
  }

  void dispose() => _changes.close();

  // --- helpers ---

  /// Emits [read]'s current value on listen and after every change.
  Stream<T> _watch<T>(T Function() read) =>
      watchChanges([_changes.stream], read);

  void _notify() => _changes.add(null);

  static int _newestFirst(DateTime a, String aId, DateTime b, String bId) {
    final byTime = b.compareTo(a);
    return byTime != 0 ? byTime : bId.compareTo(aId);
  }

  List<ExpenseWithShares> _withShares(String eventId) {
    final list = _expenses.where((e) => e.eventId == eventId).toList()
      ..sort((a, b) => _newestFirst(a.createdAt, a.id, b.createdAt, b.id));
    return [
      for (final e in list)
        ExpenseWithShares(
          e,
          _shares.where((s) => s.expenseId == e.id).toList()
            ..sort((a, b) => a.userId.compareTo(b.userId)),
        ),
    ];
  }

  List<Settlement> _settlementsOf(String eventId) =>
      _settlements.where((s) => s.eventId == eventId).toList()
        ..sort((a, b) => _newestFirst(a.createdAt, a.id, b.createdAt, b.id));

  void _setShares(String expenseId, ExpenseDraft draft) {
    _shares.removeWhere((s) => s.expenseId == expenseId);
    for (final e in draft.shares().entries) {
      _shares.add(
        ExpenseShare(expenseId: expenseId, userId: e.key, amount: e.value),
      );
    }
  }

  Event _event(String eventId) =>
      events.findEvent(eventId) ?? (throw const ExpenseNotFound());

  EventMember _member(String eventId, String userId) {
    _event(eventId);
    return events.findMembership(eventId, userId) ??
        (throw const ExpenseMembersOnly());
  }

  Expense _ownExpense(String expenseId, String userId) {
    final expense =
        _expenses.where((e) => e.id == expenseId).firstOrNull ??
        (throw const ExpenseNotFound());
    _member(expense.eventId, userId);
    if (expense.createdBy != userId) throw const ExpenseCreatorOnly();
    return expense;
  }

  void _validate(String eventId, ExpenseDraft draft) {
    final members = {for (final m in events.membersOf(eventId)) m.userId};
    final errors = draft.validate(memberIds: members);
    if (errors.isNotEmpty) throw InvalidExpenseInput(errors);
  }
}
