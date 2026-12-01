import '../../../core/money.dart';
import '../domain/expense.dart';
import '../domain/expense_draft.dart';

abstract final class ExpenseRows {
  static DateTime _time(Object? value) =>
      DateTime.parse(value as String).toLocal();

  static Money _money(Object? value) => Money((value as num).toInt());

  static Expense expense(Map<String, dynamic> row) => Expense(
    id: row['id'] as String,
    eventId: row['event_id'] as String,
    title: row['title'] as String,
    amount: _money(row['amount']),
    payerId: row['payer_id'] as String,
    splitType: SplitType.values.byName(row['split_type'] as String),
    createdBy: row['created_by'] as String,
    createdAt: _time(row['created_at']),
    note: row['note'] as String?,
  );

  static ExpenseShare share(Map<String, dynamic> row) => ExpenseShare(
    expenseId: row['expense_id'] as String,
    userId: row['user_id'] as String,
    amount: _money(row['amount']),
  );

  static ExpenseWithShares withShares(Map<String, dynamic> row) =>
      ExpenseWithShares(
        expense(row),
        [
          for (final s in row['expense_shares'] as List<dynamic>? ?? const [])
            share(s as Map<String, dynamic>),
        ]..sort((a, b) => a.userId.compareTo(b.userId)),
      );

  static Settlement settlement(Map<String, dynamic> row) => Settlement(
    id: row['id'] as String,
    eventId: row['event_id'] as String,
    fromUserId: row['from_user_id'] as String,
    toUserId: row['to_user_id'] as String,
    amount: _money(row['amount']),
    createdBy: row['created_by'] as String,
    createdAt: _time(row['created_at']),
  );

  static Map<String, dynamic> draftParams(ExpenseDraft draft) {
    final shares = draft.shares();
    return {
      'p_title': draft.title,
      'p_amount': draft.amount.kurus,
      'p_payer_id': draft.payerId,
      'p_split_type': draft.splitType.name,
      'p_participants': draft.participantIds,
      'p_amounts': draft.splitType == SplitType.custom
          ? [for (final id in draft.participantIds) shares[id]!.kurus]
          : null,
      'p_note': draft.note,
    };
  }
}
