import '../../../core/money.dart';
import '../../events/domain/event.dart';
import '../../events/domain/event_member.dart';
import '../../expenses/domain/expense.dart';
import '../../expenses/domain/settle_up.dart';

class EventMoney {
  const EventMoney({
    required this.memberIds,
    required this.expenses,
    required this.settlements,
  });

  final List<String> memberIds;
  final List<ExpenseWithShares> expenses;
  final List<Settlement> settlements;
}

class EventBalance {
  const EventBalance({
    required this.event,
    required this.balance,
    required this.iPay,
    required this.paysMe,
  });

  final Event event;

  final Money balance;

  final List<Transfer> iPay;

  final List<Transfer> paysMe;
}

class MyBalances {
  const MyBalances(this.events);

  final List<EventBalance> events;

  Money get iOwe => _sum([for (final e in events) ...e.iPay]);
  Money get owedToMe => _sum([for (final e in events) ...e.paysMe]);

  Money get net => events.fold(Money.zero, (sum, e) => sum + e.balance);

  static Money _sum(List<Transfer> transfers) =>
      transfers.fold(Money.zero, (sum, t) => sum + t.amount);
}

MyBalances myBalances({
  required List<MyEvent> events,
  required Map<String, EventMoney> moneyByEvent,
  required String userId,
}) {
  final sorted = [...events]
    ..sort((a, b) => compareByUpcoming(a.event, b.event));
  final result = <EventBalance>[];
  for (final e in sorted) {
    final money = moneyByEvent[e.event.id];
    if (money == null) continue;
    final balances = computeBalances(
      memberIds: money.memberIds,
      expenses: money.expenses,
      settlements: money.settlements,
    );
    final mine = balances[userId] ?? Money.zero;
    if (mine.isZero) continue;
    final transfers = simplifyDebts(balances);
    result.add(
      EventBalance(
        event: e.event,
        balance: mine,
        iPay: [
          for (final t in transfers)
            if (t.fromUserId == userId) t,
        ],
        paysMe: [
          for (final t in transfers)
            if (t.toUserId == userId) t,
        ],
      ),
    );
  }
  return MyBalances(result);
}
