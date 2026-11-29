import '../../../core/money.dart';
import 'expense.dart';

/// Equal split: amount / n; the remaining kuruş go one each to the
/// participants in user-id order, so the shares always sum to [amount].
/// "₺100 among 3" → 33,34 / 33,33 / 33,33. Keys are sorted by user id.
Map<String, Money> equalSplit(Money amount, Iterable<String> participantIds) {
  final ids = participantIds.toSet().toList()..sort();
  if (ids.isEmpty) throw ArgumentError('No participants');
  if (amount.isNegative) throw ArgumentError('Negative amount');
  final base = amount.kurus ~/ ids.length;
  final remainder = amount.kurus % ids.length;
  return {
    for (final (i, id) in ids.indexed)
      id: Money(base + (i < remainder ? 1 : 0)),
  };
}

/// balance = paid − owed + settlements sent − settlements received.
/// Positive: the member gets money back; negative: the member owes.
/// Every member gets an entry (0 without activity); anyone else who appears
/// in the data is included too, so the balances always sum to zero.
/// Keys are sorted by user id.
Map<String, Money> computeBalances({
  required Iterable<String> memberIds,
  required List<ExpenseWithShares> expenses,
  required List<Settlement> settlements,
}) {
  final balances = <String, int>{for (final id in memberIds) id: 0};
  void add(String userId, int kurus) =>
      balances[userId] = (balances[userId] ?? 0) + kurus;

  for (final entry in expenses) {
    add(entry.expense.payerId, entry.expense.amount.kurus);
    for (final share in entry.shares) {
      add(share.userId, -share.amount.kurus);
    }
  }
  for (final s in settlements) {
    add(s.fromUserId, s.amount.kurus);
    add(s.toUserId, -s.amount.kurus);
  }
  final ids = balances.keys.toList()..sort();
  return {for (final id in ids) id: Money(balances[id]!)};
}

/// A suggested payment.
class Transfer {
  const Transfer(this.fromUserId, this.toUserId, this.amount);

  final String fromUserId;
  final String toUserId;
  final Money amount;

  @override
  bool operator ==(Object other) =>
      other is Transfer &&
      other.fromUserId == fromUserId &&
      other.toUserId == toUserId &&
      other.amount == amount;

  @override
  int get hashCode => Object.hash(fromUserId, toUserId, amount);

  @override
  String toString() => 'Transfer($fromUserId → $toUserId, ${amount.kurus})';
}

/// Simplified ("sadeleştirilmiş", not optimal) settle-up: repeatedly the
/// largest debtor pays the largest creditor as much as possible. Ties go to
/// the smaller user id. At most n−1 transfers, none of zero. The balances
/// must sum to zero.
List<Transfer> simplifyDebts(Map<String, Money> balances) {
  final open = <String, int>{
    for (final e in balances.entries)
      if (e.value.kurus != 0) e.key: e.value.kurus,
  };
  if (open.values.fold(0, (a, b) => a + b) != 0) {
    throw ArgumentError('Balances must sum to zero');
  }

  /// The id with the largest [score]; ties to the smaller id.
  String pick(bool Function(int) where, int Function(int) score) {
    String? best;
    for (final id in open.keys) {
      final value = open[id]!;
      if (!where(value)) continue;
      if (best == null ||
          score(value) > score(open[best]!) ||
          (score(value) == score(open[best]!) && id.compareTo(best) < 0)) {
        best = id;
      }
    }
    return best!;
  }

  final transfers = <Transfer>[];
  while (open.isNotEmpty) {
    final creditor = pick((v) => v > 0, (v) => v);
    final debtor = pick((v) => v < 0, (v) => -v);
    final credit = open[creditor]!;
    final debt = -open[debtor]!;
    final amount = credit < debt ? credit : debt;
    transfers.add(Transfer(debtor, creditor, Money(amount)));
    for (final (id, change) in [(creditor, -amount), (debtor, amount)]) {
      final left = open[id]! + change;
      if (left == 0) {
        open.remove(id);
      } else {
        open[id] = left;
      }
    }
  }
  return transfers;
}
