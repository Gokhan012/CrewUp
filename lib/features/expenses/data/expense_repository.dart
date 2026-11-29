import '../../../core/money.dart';
import '../domain/expense.dart';
import '../domain/expense_draft.dart';

/// Expenses and settlements of an event. Every method throws an
/// `ExpenseFailure` on error. `userId` parameters are the acting, signed-in
/// user (auth.uid() in the backend).
abstract interface class ExpenseRepository {
  /// Expenses with their shares, newest first; updates live.
  Stream<List<ExpenseWithShares>> watchExpenses(String eventId);

  /// Settlements, newest first; updates live.
  Stream<List<Settlement>> watchSettlements(String eventId);

  /// Members whose rsvp is not "no" (the event owner always).
  Future<Expense> addExpense(
    String eventId,
    ExpenseDraft draft, {
    required String userId,
  });

  /// Only the creator; replaces the shares.
  Future<Expense> updateExpense(
    String expenseId,
    ExpenseDraft draft, {
    required String userId,
  });

  /// Only the creator; deletes the shares too.
  Future<void> deleteExpense(String expenseId, {required String userId});

  /// Records a payment; [userId] must be [fromUserId] or [toUserId], both
  /// members, amount > 0.
  Future<Settlement> addSettlement(
    String eventId, {
    required String fromUserId,
    required String toUserId,
    required Money amount,
    required String userId,
  });

  /// Only the creator.
  Future<void> deleteSettlement(String settlementId, {required String userId});
}
