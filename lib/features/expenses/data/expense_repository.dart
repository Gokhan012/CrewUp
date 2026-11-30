import '../../../core/money.dart';
import '../domain/expense.dart';
import '../domain/expense_draft.dart';

abstract interface class ExpenseRepository {
  Stream<List<ExpenseWithShares>> watchExpenses(String eventId);

  Stream<List<Settlement>> watchSettlements(String eventId);

  Future<Expense> addExpense(
    String eventId,
    ExpenseDraft draft, {
    required String userId,
  });

  Future<Expense> updateExpense(
    String expenseId,
    ExpenseDraft draft, {
    required String userId,
  });

  Future<void> deleteExpense(String expenseId, {required String userId});

  Future<Settlement> addSettlement(
    String eventId, {
    required String fromUserId,
    required String toUserId,
    required Money amount,
    required String userId,
  });

  Future<void> deleteSettlement(String settlementId, {required String userId});
}
