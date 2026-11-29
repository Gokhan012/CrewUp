import 'dart:math';

import 'package:etkinlik_organizatoru/core/money.dart';
import 'package:etkinlik_organizatoru/features/expenses/domain/expense.dart';
import 'package:etkinlik_organizatoru/features/expenses/domain/expense_draft.dart';
import 'package:etkinlik_organizatoru/features/expenses/domain/settle_up.dart';
import 'package:flutter_test/flutter_test.dart';

final _t0 = DateTime(2026, 11, 1);
var _n = 0;

/// An expense with shares from [shares] (kuruş per user).
ExpenseWithShares _expense(String payer, int amount, Map<String, int> shares) {
  final id = 'x${_n++}';
  return ExpenseWithShares(
    Expense(
      id: id,
      eventId: 'e',
      title: id,
      amount: Money(amount),
      payerId: payer,
      splitType: SplitType.custom,
      createdBy: payer,
      createdAt: _t0,
    ),
    [
      for (final e in shares.entries)
        ExpenseShare(expenseId: id, userId: e.key, amount: Money(e.value)),
    ],
  );
}

/// An equally split expense.
ExpenseWithShares _equal(String payer, int amount, List<String> among) =>
    _expense(payer, amount, {
      for (final e in equalSplit(Money(amount), among).entries)
        e.key: e.value.kurus,
    });

Settlement _paid(String from, String to, int amount) => Settlement(
  id: 's${_n++}',
  eventId: 'e',
  fromUserId: from,
  toUserId: to,
  amount: Money(amount),
  createdBy: from,
  createdAt: _t0,
);

Map<String, int> _balances(
  List<String> members,
  List<ExpenseWithShares> expenses, [
  List<Settlement> settlements = const [],
]) => computeBalances(
  memberIds: members,
  expenses: expenses,
  settlements: settlements,
).map((k, v) => MapEntry(k, v.kurus));

List<(String, String, int)> _transfers(Map<String, int> balances) => [
  for (final t in simplifyDebts(balances.map((k, v) => MapEntry(k, Money(v)))))
    (t.fromUserId, t.toUserId, t.amount.kurus),
];

void main() {
  group('equalSplit', () {
    Map<String, int> split(int kurus, List<String> ids) =>
        equalSplit(Money(kurus), ids).map((k, v) => MapEntry(k, v.kurus));

    test('₺100 among 3: the extra kuruş goes to the first id', () {
      expect(split(10000, ['c', 'a', 'b']), {'a': 3334, 'b': 3333, 'c': 3333});
    });

    test('₺0,01 among 2', () {
      expect(split(1, ['b', 'a']), {'a': 1, 'b': 0});
    });

    test('₺10 among 4 divides evenly', () {
      expect(split(1000, ['a', 'b', 'c', 'd']), {
        'a': 250,
        'b': 250,
        'c': 250,
        'd': 250,
      });
    });

    test('large amount: ₺1.000.000 among 7', () {
      final shares = split(100000000, ['g', 'f', 'e', 'd', 'c', 'b', 'a']);
      expect(shares['a'], 14285715);
      expect(shares['b'], 14285715);
      expect(shares['c'], 14285714);
      expect(shares.values.reduce((a, b) => a + b), 100000000);
    });

    test('keys sorted by id, duplicates ignored, always sums up', () {
      expect(split(1001, ['b', 'a', 'b']).keys, ['a', 'b']);
      final random = Random(5);
      for (var i = 0; i < 1000; i++) {
        final amount = random.nextInt(10000000);
        final ids = [for (var j = 0; j < 1 + random.nextInt(9); j++) 'u$j'];
        final shares = split(amount, ids);
        expect(shares.values.reduce((a, b) => a + b), amount);
        expect(
          shares.values.reduce(max) - shares.values.reduce(min),
          lessThanOrEqualTo(1),
        );
      }
    });

    test('no participants is an error', () {
      expect(() => equalSplit(const Money(100), const []), throwsArgumentError);
    });
  });

  group('ExpenseDraft validation', () {
    const members = {'a', 'b', 'c'};
    ExpenseDraft draft({
      String title = 'Market',
      int amount = 10000,
      String payer = 'a',
      SplitType split = SplitType.equal,
      List<String> among = const ['a', 'b'],
      Map<String, int> custom = const {},
    }) => ExpenseDraft(
      title: title,
      amount: Money(amount),
      payerId: payer,
      splitType: split,
      participantIds: among,
      customShares: custom.map((k, v) => MapEntry(k, Money(v))),
    );
    List<ExpenseFieldError> errors(ExpenseDraft d) =>
        d.validate(memberIds: members);

    test('valid equal and custom drafts', () {
      expect(errors(draft()), isEmpty);
      expect(
        errors(
          draft(
            split: SplitType.custom,
            among: ['a', 'b', 'c'],
            custom: {'a': 0, 'b': 2500, 'c': 7500},
          ),
        ),
        isEmpty,
      );
    });

    test('title 2-60', () {
      expect(errors(draft(title: ' ')), [ExpenseFieldError.titleRequired]);
      expect(errors(draft(title: 'a')), [ExpenseFieldError.titleTooShort]);
      expect(errors(draft(title: 'ş' * 61)), [ExpenseFieldError.titleTooLong]);
    });

    test('amount > 0 and at most ₺1.000.000', () {
      expect(errors(draft(amount: 0)), [ExpenseFieldError.amountNotPositive]);
      expect(errors(draft(amount: -5)), [ExpenseFieldError.amountNotPositive]);
      expect(errors(draft(amount: 100000000)), isEmpty);
      expect(errors(draft(amount: 100000001)), [
        ExpenseFieldError.amountTooLarge,
      ]);
    });

    test('participants and payer must be members', () {
      expect(errors(draft(among: [])), [ExpenseFieldError.noParticipants]);
      expect(errors(draft(payer: 'x')), [ExpenseFieldError.payerNotMember]);
      expect(errors(draft(among: ['a', 'x'])), [
        ExpenseFieldError.participantNotMember,
      ]);
    });

    test('custom shares: each >= 0 and summing exactly', () {
      expect(
        errors(draft(split: SplitType.custom, custom: {'a': 5000, 'b': 4999})),
        [ExpenseFieldError.sharesDontSum],
      );
      expect(
        errors(draft(split: SplitType.custom, custom: {'a': 5000, 'b': 5001})),
        [ExpenseFieldError.sharesDontSum],
      );
      expect(
        errors(draft(split: SplitType.custom, custom: {'a': 10001, 'b': -1})),
        [ExpenseFieldError.shareNegative],
      );
      // A participant without an amount counts as 0.
      expect(
        errors(draft(split: SplitType.custom, custom: {'a': 10000})),
        isEmpty,
      );
    });

    test('shares() for both split types', () {
      expect(draft(amount: 10000, among: ['c', 'a', 'b']).shares(), {
        'a': const Money(3334),
        'b': const Money(3333),
        'c': const Money(3333),
      });
      expect(draft(split: SplitType.custom, custom: {'a': 10000}).shares(), {
        'a': const Money(10000),
        'b': Money.zero,
      });
    });
  });

  group('2 people', () {
    test('one expense', () {
      final b = _balances(
        ['a', 'b'],
        [
          _equal('a', 10000, ['a', 'b']),
        ],
      );
      expect(b, {'a': 5000, 'b': -5000});
      expect(_transfers(b), [('b', 'a', 5000)]);
    });

    test('both paid something', () {
      final b = _balances(
        ['a', 'b'],
        [
          _equal('a', 10000, ['a', 'b']),
          _equal('b', 3000, ['a', 'b']),
        ],
      );
      expect(b, {'a': 3500, 'b': -3500});
      expect(_transfers(b), [('b', 'a', 3500)]);
    });

    test('a member without expenses has balance 0', () {
      final b = _balances(
        ['a', 'b', 'z'],
        [
          _equal('a', 10000, ['a', 'b']),
        ],
      );
      expect(b['z'], 0);
    });
  });

  group('3 people', () {
    test('one member ends at zero', () {
      final b = _balances(
        ['a', 'b', 'c'],
        [
          _equal('a', 9000, ['a', 'b', 'c']),
          _equal('b', 6000, ['b', 'c']),
        ],
      );
      expect(b, {'a': 6000, 'b': 0, 'c': -6000});
      expect(_transfers(b), [('c', 'a', 6000)]);
    });

    test('rounding: ₺100 among 3, tie broken by user id', () {
      final b = _balances(
        ['a', 'b', 'c'],
        [
          _equal('a', 10000, ['a', 'b', 'c']),
        ],
      );
      expect(b, {'a': 6666, 'b': -3333, 'c': -3333});
      expect(_transfers(b), [('b', 'a', 3333), ('c', 'a', 3333)]);
    });

    test('partial payment reduces one debt', () {
      final b = _balances(
        ['a', 'b', 'c'],
        [
          _equal('a', 10000, ['a', 'b', 'c']),
        ],
        [_paid('b', 'a', 2000)],
      );
      expect(b, {'a': 4666, 'b': -1333, 'c': -3333});
      expect(_transfers(b), [('c', 'a', 3333), ('b', 'a', 1333)]);
    });
  });

  group('4 people', () {
    final expenses = [
      _equal('a', 40000, ['a', 'b', 'c', 'd']),
      _expense('b', 20000, {'a': 5000, 'b': 0, 'c': 10000, 'd': 5000}),
      _equal('c', 8000, ['c', 'd']),
    ];

    test('mixed equal and custom splits', () {
      final b = _balances(['a', 'b', 'c', 'd'], expenses);
      expect(b, {'a': 25000, 'b': 10000, 'c': -16000, 'd': -19000});
      expect(_transfers(b), [
        ('d', 'a', 19000),
        ('c', 'b', 10000),
        ('c', 'a', 6000),
      ]);
    });

    test('everything settled', () {
      final b = _balances(
        ['a', 'b', 'c', 'd'],
        expenses,
        [_paid('d', 'a', 19000), _paid('c', 'b', 10000), _paid('c', 'a', 6000)],
      );
      expect(b.values.every((v) => v == 0), isTrue);
      expect(_transfers(b), isEmpty);
    });
  });

  test('settlement overshoots after an expense is deleted', () {
    final expense = _equal('a', 10000, ['a', 'b']);
    final settlement = _paid('b', 'a', 5000);
    final before = _balances(['a', 'b'], [expense], [settlement]);
    expect(before, {'a': 0, 'b': 0});
    expect(_transfers(before), isEmpty);

    final after = _balances(['a', 'b'], [], [settlement]);
    expect(after, {'a': -5000, 'b': 5000});
    expect(_transfers(after), [('a', 'b', 5000)]);
  });

  test('simplifyDebts rejects balances that do not sum to zero', () {
    expect(
      () => simplifyDebts({'a': const Money(1), 'b': Money.zero}),
      throwsArgumentError,
    );
    expect(simplifyDebts(const {}), isEmpty);
  });

  test('randomized: 500 events', () {
    final random = Random(2026);
    for (var event = 0; event < 500; event++) {
      final n = 2 + random.nextInt(7);
      final members = [for (var i = 0; i < n; i++) 'u$i'];
      final expenses = <ExpenseWithShares>[];
      for (var e = 0; e < 1 + random.nextInt(15); e++) {
        final amount = 1 + random.nextInt(100000000);
        final among = members.where((_) => random.nextBool()).toList();
        if (among.isEmpty) among.add(members[random.nextInt(n)]);
        final payer = members[random.nextInt(n)];
        Map<String, int> shares;
        if (random.nextBool()) {
          shares = equalSplit(
            Money(amount),
            among,
          ).map((k, v) => MapEntry(k, v.kurus));
        } else {
          // Random custom split: cut [0, amount] at random points.
          final cuts = [
            0,
            for (var i = 1; i < among.length; i++) random.nextInt(amount + 1),
            amount,
          ]..sort();
          shares = {
            for (final (i, id) in among.indexed) id: cuts[i + 1] - cuts[i],
          };
        }
        expect(shares.values.reduce((a, b) => a + b), amount);
        expect(shares.values.every((v) => v >= 0), isTrue);
        expenses.add(_expense(payer, amount, shares));
      }
      final settlements = [
        for (var s = 0; s < random.nextInt(3); s++)
          _paid(
            members[random.nextInt(n)],
            members[random.nextInt(n)],
            1 + random.nextInt(50000),
          ),
      ];

      final balances = _balances(members, expenses, settlements);
      expect(balances.values.reduce((a, b) => a + b), 0, reason: '#$event');

      final transfers = _transfers(balances);
      expect(transfers.length, lessThanOrEqualTo(n - 1), reason: '#$event');
      final applied = Map.of(balances);
      for (final (from, to, amount) in transfers) {
        expect(amount, greaterThan(0));
        expect(balances[from], lessThan(0), reason: 'payer is a debtor');
        expect(balances[to], greaterThan(0), reason: 'payee is a creditor');
        applied[from] = applied[from]! + amount;
        applied[to] = applied[to]! - amount;
      }
      expect(applied.values.every((v) => v == 0), isTrue, reason: '#$event');
    }
  });
}
