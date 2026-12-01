import 'dart:io';

import 'package:etkinlik_organizatoru/core/money.dart';
import 'package:etkinlik_organizatoru/features/expenses/data/expense_rows.dart';
import 'package:etkinlik_organizatoru/features/expenses/data/supabase_expense_errors.dart';
import 'package:etkinlik_organizatoru/features/expenses/domain/expense.dart';
import 'package:etkinlik_organizatoru/features/expenses/domain/expense_draft.dart';
import 'package:etkinlik_organizatoru/features/expenses/domain/expense_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('errors', () {
    ExpenseFailure raised(String code) =>
        mapExpenseError(PostgrestException(message: code, code: 'P0001'));
    expect(raised('EVENT_NOT_FOUND'), isA<ExpenseNotFound>());
    expect(raised('EXPENSE_NOT_FOUND'), isA<ExpenseNotFound>());
    expect(raised('SETTLEMENT_NOT_FOUND'), isA<ExpenseNotFound>());
    expect(raised('NOT_MEMBER'), isA<ExpenseMembersOnly>());
    expect(raised('DECLINED_CANT_ADD'), isA<ExpenseDeclinedMember>());
    expect(raised('NOT_CREATOR'), isA<ExpenseCreatorOnly>());
    expect(raised('PARTIES_ONLY'), isA<SettlementPartiesOnly>());
    expect(raised('NOT_SETTLEMENT_CREATOR'), isA<SettlementCreatorOnly>());
    expect(raised('INVALID_SETTLEMENT'), isA<InvalidSettlement>());
    expect(raised('INVALID_INPUT'), isA<InvalidExpenseInput>());
    expect(raised('NEW'), isA<UnknownExpenseFailure>());
    expect(
      mapExpenseError(const SocketException('x')),
      isA<ExpenseNetworkFailure>(),
    );
    expect(
      mapExpenseError(const ExpenseCreatorOnly()),
      isA<ExpenseCreatorOnly>(),
    );
  });

  test('rows', () {
    final entry = ExpenseRows.withShares({
      'id': 'x1',
      'event_id': 'e1',
      'title': 'Kömür',
      'amount': 10000,
      'payer_id': 'u2',
      'split_type': 'equal',
      'note': null,
      'created_by': 'u1',
      'created_at': '2026-11-20T07:30:00+00:00',
      'expense_shares': [
        {'expense_id': 'x1', 'user_id': 'u2', 'amount': 5000},
        {'expense_id': 'x1', 'user_id': 'u1', 'amount': 5000},
      ],
    });
    expect(entry.expense.amount, const Money(10000));
    expect(entry.expense.splitType, SplitType.equal);
    expect(
      entry.expense.createdAt,
      DateTime.utc(2026, 11, 20, 7, 30).toLocal(),
    );
    expect(entry.shares.map((s) => s.userId), ['u1', 'u2']);
    final settlement = ExpenseRows.settlement({
      'id': 's1',
      'event_id': 'e1',
      'from_user_id': 'u1',
      'to_user_id': 'u2',
      'amount': 250,
      'created_by': 'u1',
      'created_at': '2026-11-20T07:30:00+00:00',
    });
    expect(settlement.amount, const Money(250));
    expect(settlement.toUserId, 'u2');
  });

  test('draft parameters: amounts follow the participants', () {
    ExpenseDraft draft(SplitType type) => ExpenseDraft(
      title: ' Kömür ',
      amount: const Money(100),
      payerId: 'u1',
      splitType: type,
      participantIds: ['u2', 'u1'],
      customShares: const {'u1': Money(30), 'u2': Money(70)},
    );
    expect(ExpenseRows.draftParams(draft(SplitType.custom)), {
      'p_title': 'Kömür',
      'p_amount': 100,
      'p_payer_id': 'u1',
      'p_split_type': 'custom',
      'p_participants': ['u1', 'u2'],
      'p_amounts': [30, 70],
      'p_note': null,
    });
    expect(ExpenseRows.draftParams(draft(SplitType.equal))['p_amounts'], null);
  });
}
