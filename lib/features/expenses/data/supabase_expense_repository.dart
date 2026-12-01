import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/money.dart';
import '../../../core/supabase_realtime.dart';
import '../domain/expense.dart';
import '../domain/expense_draft.dart';
import '../domain/expense_failure.dart';
import 'expense_repository.dart';
import 'expense_rows.dart';
import 'supabase_expense_errors.dart';

class SupabaseExpenseRepository implements ExpenseRepository {
  SupabaseExpenseRepository(this._client);

  final SupabaseClient _client;

  Future<T> _guard<T>(String operation, Future<T> Function() action) async {
    try {
      return await action();
    } catch (error, stack) {
      AppLogger.error('EXPENSES', operation, error, stack);
      throw mapExpenseError(error);
    }
  }

  RealtimeChannel Function(RealtimeChannel, void Function()) _listen(
    String eventId,
    String table,
  ) =>
      (channel, refresh) => channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'event_id',
          value: eventId,
        ),
        callback: (_) => refresh(),
      );

  @override
  Stream<List<ExpenseWithShares>> watchExpenses(String eventId) =>
      realtimeQuery(
        client: _client,
        name: 'expenses-$eventId',
        fetch: () => _guard('expenses.watch', () async {
          final rows = await _client
              .from('expenses')
              .select('*, expense_shares(*)')
              .eq('event_id', eventId)
              .order('created_at', ascending: false)
              .order('id', ascending: false);
          return [for (final row in rows) ExpenseRows.withShares(row)];
        }),
        listen: _listen(eventId, 'expenses'),
      );

  @override
  Stream<List<Settlement>> watchSettlements(String eventId) => realtimeQuery(
    client: _client,
    name: 'settlements-$eventId',
    fetch: () => _guard('expenses.watchSettlements', () async {
      final rows = await _client
          .from('settlements')
          .select()
          .eq('event_id', eventId)
          .order('created_at', ascending: false)
          .order('id', ascending: false);
      return [for (final row in rows) ExpenseRows.settlement(row)];
    }),
    listen: _listen(eventId, 'settlements'),
  );

  Future<void> _validate(String eventId, ExpenseDraft draft) async {
    final rows = await _client
        .from('event_members')
        .select('user_id')
        .eq('event_id', eventId);
    final errors = draft.validate(
      memberIds: {for (final row in rows) row['user_id'] as String},
    );
    if (rows.isNotEmpty && errors.isNotEmpty) throw InvalidExpenseInput(errors);
  }

  @override
  Future<Expense> addExpense(
    String eventId,
    ExpenseDraft draft, {
    required String userId,
  }) => _guard('expenses.add', () async {
    await _validate(eventId, draft);
    final row = await _client.rpc(
      'add_expense',
      params: {'p_event_id': eventId, ...ExpenseRows.draftParams(draft)},
    );
    return ExpenseRows.expense(row as Map<String, dynamic>);
  });

  @override
  Future<Expense> updateExpense(
    String expenseId,
    ExpenseDraft draft, {
    required String userId,
  }) => _guard('expenses.update', () async {
    final existing = await _client
        .from('expenses')
        .select('event_id')
        .eq('id', expenseId)
        .maybeSingle();
    if (existing == null) throw const ExpenseNotFound();
    await _validate(existing['event_id'] as String, draft);
    final row = await _client.rpc(
      'update_expense',
      params: {'p_expense_id': expenseId, ...ExpenseRows.draftParams(draft)},
    );
    return ExpenseRows.expense(row as Map<String, dynamic>);
  });

  @override
  Future<void> deleteExpense(String expenseId, {required String userId}) =>
      _guard('expenses.delete', () async {
        await _client.rpc(
          'delete_expense',
          params: {'p_expense_id': expenseId},
        );
      });

  @override
  Future<Settlement> addSettlement(
    String eventId, {
    required String fromUserId,
    required String toUserId,
    required Money amount,
    required String userId,
  }) => _guard('expenses.addSettlement', () async {
    final row = await _client.rpc(
      'add_settlement',
      params: {
        'p_event_id': eventId,
        'p_from_user_id': fromUserId,
        'p_to_user_id': toUserId,
        'p_amount': amount.kurus,
      },
    );
    return ExpenseRows.settlement(row as Map<String, dynamic>);
  });

  @override
  Future<void> deleteSettlement(
    String settlementId, {
    required String userId,
  }) => _guard('expenses.deleteSettlement', () async {
    await _client.rpc(
      'delete_settlement',
      params: {'p_settlement_id': settlementId},
    );
  });
}
