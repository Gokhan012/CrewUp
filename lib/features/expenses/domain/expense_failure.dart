import '../../../core/domain_failure.dart';
import 'expense_draft.dart';

/// Errors an `ExpenseRepository` can throw. The Supabase implementation maps
/// its errors to the same set.
sealed class ExpenseFailure implements DomainFailure {
  const ExpenseFailure();
}

/// The event, expense or settlement doesn't exist (or isn't visible).
final class ExpenseNotFound extends ExpenseFailure {
  const ExpenseNotFound();
}

final class ExpenseMembersOnly extends ExpenseFailure {
  const ExpenseMembersOnly();
}

/// A member who answered "no" can't add expenses (the event owner can).
final class ExpenseDeclinedMember extends ExpenseFailure {
  const ExpenseDeclinedMember();
}

/// Edit and delete: only the creator of the expense.
final class ExpenseCreatorOnly extends ExpenseFailure {
  const ExpenseCreatorOnly();
}

final class InvalidExpenseInput extends ExpenseFailure {
  const InvalidExpenseInput(this.errors);

  final List<ExpenseFieldError> errors;
}

/// A settlement is recorded only by its payer or its receiver.
final class SettlementPartiesOnly extends ExpenseFailure {
  const SettlementPartiesOnly();
}

/// Payer and receiver must be two different members; amount > 0.
final class InvalidSettlement extends ExpenseFailure {
  const InvalidSettlement();
}

/// Only the person who recorded a settlement deletes it.
final class SettlementCreatorOnly extends ExpenseFailure {
  const SettlementCreatorOnly();
}

final class ExpenseNetworkFailure extends ExpenseFailure {
  const ExpenseNetworkFailure();
}

final class UnknownExpenseFailure extends ExpenseFailure {
  const UnknownExpenseFailure([this.cause]);

  /// Original error, for debugging only; never shown to the user.
  final Object? cause;
}
