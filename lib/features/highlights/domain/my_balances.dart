import '../../../core/money.dart';
import '../../events/domain/event.dart';
import '../../events/domain/event_member.dart';
import '../../expenses/domain/expense.dart';
import '../../expenses/domain/settle_up.dart';

/// The money data of one event.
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

/// My balance in one event and the simplified payments that involve me.
class EventBalance {
  const EventBalance({
    required this.event,
    required this.balance,
    required this.iPay,
    required this.paysMe,
  });

  final Event event;

  /// Positive: I get money back; negative: I owe.
  final Money balance;

  /// Payments I should make ("kime ne ödeyeceğim").
  final List<Transfer> iPay;

  /// Payments I should receive ("kim bana ödeyecek").
  final List<Transfer> paysMe;
}

/// My balances across events.
class MyBalances {
  const MyBalances(this.events);

  /// Events where I owe or am owed something, in upcoming order.
  final List<EventBalance> events;

  Money get iOwe => _sum([for (final e in events) ...e.iPay]);
  Money get owedToMe => _sum([for (final e in events) ...e.paysMe]);

  /// Sum of my per-event balances (= [owedToMe] − [iOwe]).
  Money get net => events.fold(Money.zero, (sum, e) => sum + e.balance);

  static Money _sum(List<Transfer> transfers) =>
      transfers.fold(Money.zero, (sum, t) => sum + t.amount);
}

/// My balance per event, with the existing balance and simplified
/// settle-up rules ([computeBalances], [simplifyDebts]). Events whose
/// money isn't in [moneyByEvent] or where I'm settled are left out.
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
