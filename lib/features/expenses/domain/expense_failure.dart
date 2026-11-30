import '../../../core/domain_failure.dart';
import 'expense_draft.dart';

sealed class ExpenseFailure implements DomainFailure {
  const ExpenseFailure();
}

final class ExpenseNotFound extends ExpenseFailure {
  const ExpenseNotFound();
}

final class ExpenseMembersOnly extends ExpenseFailure {
  const ExpenseMembersOnly();
}

final class ExpenseDeclinedMember extends ExpenseFailure {
  const ExpenseDeclinedMember();
}

final class ExpenseCreatorOnly extends ExpenseFailure {
  const ExpenseCreatorOnly();
}

final class InvalidExpenseInput extends ExpenseFailure {
  const InvalidExpenseInput(this.errors);

  final List<ExpenseFieldError> errors;
}

final class SettlementPartiesOnly extends ExpenseFailure {
  const SettlementPartiesOnly();
}

final class InvalidSettlement extends ExpenseFailure {
  const InvalidSettlement();
}

final class SettlementCreatorOnly extends ExpenseFailure {
  const SettlementCreatorOnly();
}

final class ExpenseNetworkFailure extends ExpenseFailure {
  const ExpenseNetworkFailure();
}

final class UnknownExpenseFailure extends ExpenseFailure {
  const UnknownExpenseFailure([this.cause]);

  final Object? cause;
}
