import '../../../core/money.dart';
import 'expense.dart';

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

List<Transfer> simplifyDebts(Map<String, Money> balances) {
  final open = <String, int>{
    for (final e in balances.entries)
      if (e.value.kurus != 0) e.key: e.value.kurus,
  };
  if (open.values.fold(0, (a, b) => a + b) != 0) {
    throw ArgumentError('Balances must sum to zero');
  }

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
