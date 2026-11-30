import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/money.dart';
import '../../events/presentation/events_providers.dart';
import '../data/expense_repository.dart';
import '../data/fake_expense_repository.dart';
import '../domain/expense.dart';
import '../domain/settle_up.dart';

final expenseRepositoryProvider = Provider<ExpenseRepository>((ref) {
  final repository = FakeExpenseRepository(
    events: ref.watch(fakeEventRepositoryProvider),
  );
  ref.onDispose(repository.dispose);
  return repository;
});

final expensesProvider = StreamProvider.autoDispose
    .family<List<ExpenseWithShares>, String>(
      (ref, eventId) =>
          ref.watch(expenseRepositoryProvider).watchExpenses(eventId),
    );

final settlementsProvider = StreamProvider.autoDispose
    .family<List<Settlement>, String>(
      (ref, eventId) =>
          ref.watch(expenseRepositoryProvider).watchSettlements(eventId),
    );

final eventBalancesProvider = Provider.autoDispose
    .family<Map<String, Money>?, String>((ref, eventId) {
      final members = ref.watch(eventMembersProvider(eventId)).value;
      final expenses = ref.watch(expensesProvider(eventId)).value;
      final settlements = ref.watch(settlementsProvider(eventId)).value;
      if (members == null || expenses == null || settlements == null) {
        return null;
      }
      return computeBalances(
        memberIds: [for (final m in members) m.userId],
        expenses: expenses,
        settlements: settlements,
      );
    });
