import '../../../core/money.dart';
import '../../events/domain/event.dart';
import '../domain/expense.dart';
import '../domain/settle_up.dart';

const _ece = 'user-1';
const _mert = 'user-2';
const _selin = 'user-3';
const _berk = 'user-4';

({
  List<Expense> expenses,
  List<ExpenseShare> shares,
  List<Settlement> settlements,
})
fakeSeedExpenses(Event? Function(String eventId) findEvent) {
  final expenses = <Expense>[];
  final shares = <ExpenseShare>[];
  final settlements = <Settlement>[];

  void expense(
    String eventId,
    int index,
    String title,
    int lira,
    String payer, {
    List<String>? equalAmong,
    Map<String, int>? customLira,
  }) {
    final event = findEvent(eventId);
    if (event == null) return;
    final id = 'expense-${eventId.split('-').last}-$index';
    final amount = Money.lira(lira);
    expenses.add(
      Expense(
        id: id,
        eventId: eventId,
        title: title,
        amount: amount,
        payerId: payer,
        splitType: equalAmong != null ? SplitType.equal : SplitType.custom,
        createdBy: payer,
        createdAt: event.createdAt.add(Duration(days: 1, hours: index)),
      ),
    );
    final split = equalAmong != null
        ? equalSplit(amount, equalAmong)
        : customLira!.map((k, v) => MapEntry(k, Money.lira(v)));
    for (final e in split.entries) {
      shares.add(ExpenseShare(expenseId: id, userId: e.key, amount: e.value));
    }
  }

  void settlement(String eventId, int index, String from, String to, int lira) {
    final event = findEvent(eventId);
    if (event == null) return;
    settlements.add(
      Settlement(
        id: 'settlement-${eventId.split('-').last}-$index',
        eventId: eventId,
        fromUserId: from,
        toUserId: to,
        amount: Money.lira(lira),
        createdBy: from,
        createdAt: event.createdAt.add(Duration(days: 2, hours: index)),
      ),
    );
  }

  const all = [_ece, _mert, _selin, _berk];
  expense('event-1', 1, 'Market alışverişi', 900, _ece, equalAmong: all);
  expense(
    'event-1',
    2,
    'Mangal kömürü',
    240,
    _mert,
    equalAmong: [_ece, _mert, _berk],
  );
  expense(
    'event-1',
    3,
    'İçecekler',
    350,
    _berk,
    customLira: {_ece: 100, _mert: 150, _berk: 100},
  );
  expense(
    'event-1',
    4,
    'Otopark',
    100,
    _selin,
    equalAmong: [_ece, _mert, _selin],
  );
  settlement('event-1', 1, _mert, _ece, 100);

  expense(
    'event-3',
    1,
    'Pasta',
    1200,
    _selin,
    equalAmong: [_selin, _ece, _berk],
  );
  expense('event-3', 2, 'Süsleme', 450, _ece, equalAmong: [_ece, _selin]);

  const party = [_ece, _mert, _berk];
  expense('event-5', 1, 'Pizza', 900, _mert, equalAmong: party);
  expense('event-5', 2, 'Buz ve içecek', 300, _ece, equalAmong: party);
  settlement('event-5', 1, _berk, _mert, 400);
  settlement('event-5', 2, _ece, _mert, 100);

  return (expenses: expenses, shares: shares, settlements: settlements);
}
