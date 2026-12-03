import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/app_config.dart';
import '../../../core/money.dart';
import '../../events/presentation/events_providers.dart';
import '../data/expense_repository.dart';
import '../data/fake_expense_repository.dart';
import '../data/receipt_scanner.dart';
import '../data/supabase_expense_repository.dart';
import '../domain/expense.dart';
import '../domain/settle_up.dart';

final expenseRepositoryProvider = Provider<ExpenseRepository>((ref) {
  if (ref.watch(appConfigProvider).isSupabase) {
    return SupabaseExpenseRepository(Supabase.instance.client);
  }
  final repository = FakeExpenseRepository(
    events: ref.watch(fakeEventRepositoryProvider),
  );
  ref.onDispose(repository.dispose);
  return repository;
});

final receiptScannerProvider = Provider<ReceiptScanner?>(
  (ref) => ref.watch(appConfigProvider).isSupabase
      ? CloudReceiptScanner(Supabase.instance.client)
      : null,
);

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
