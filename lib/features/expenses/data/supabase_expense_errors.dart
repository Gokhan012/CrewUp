import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase_network.dart';
import '../domain/expense_failure.dart';

ExpenseFailure mapExpenseError(Object error) {
  if (error is ExpenseFailure) return error;
  if (error is PostgrestException) {
    switch (error.message.trim()) {
      case 'EVENT_NOT_FOUND' || 'EXPENSE_NOT_FOUND' || 'SETTLEMENT_NOT_FOUND':
        return const ExpenseNotFound();
      case 'NOT_MEMBER':
        return const ExpenseMembersOnly();
      case 'DECLINED_CANT_ADD':
        return const ExpenseDeclinedMember();
      case 'NOT_CREATOR':
        return const ExpenseCreatorOnly();
      case 'PARTIES_ONLY':
        return const SettlementPartiesOnly();
      case 'NOT_SETTLEMENT_CREATOR':
        return const SettlementCreatorOnly();
      case 'INVALID_SETTLEMENT':
        return const InvalidSettlement();
      case 'INVALID_INPUT':
        return const InvalidExpenseInput([]);
      case 'NOT_AUTHENTICATED':
        return UnknownExpenseFailure(error);
    }
    switch (error.code) {
      case '23514' || '22001' || '23502':
        return const InvalidExpenseInput([]);
      case 'PGRST116':
        return const ExpenseNotFound();
    }
  }
  if (isSupabaseNetworkError(error)) return const ExpenseNetworkFailure();
  return UnknownExpenseFailure(error);
}
