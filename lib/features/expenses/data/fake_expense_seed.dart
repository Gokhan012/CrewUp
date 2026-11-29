import '../../../core/money.dart';
import '../../events/domain/event.dart';
import '../domain/expense.dart';
import '../domain/settle_up.dart';

// Seeded users from fake_auth_seed.dart (user ids sort in this order).
const _ece = 'user-1';
const _mert = 'user-2';
const _selin = 'user-3';
const _berk = 'user-4';

/// Expenses matching fake_event_seed.dart.
///
/// Belgrad Ormanı Pikniği (event-1):
///   1. Market alışverişi  ₺900,00  Ece pays, equal among all 4 → 225,00 each
///   2. Mangal kömürü      ₺240,00  Mert pays, equal among Ece, Mert, Berk
///                                  (Selin left out) → 80,00 each
///   3. İçecekler          ₺350,00  Berk pays, custom: Ece 100,00,
///                                  Mert 150,00, Berk 100,00
///   4. Otopark            ₺100,00  Selin pays, equal among Ece, Mert, Selin
///                                  (Berk left out) → Ece 33,34 (first id),
///                                  Mert 33,33, Selin 33,33
///   Settlement: Mert → Ece ₺100,00 (partial).
///   Paid:   Ece 900,00 · Mert 240,00 · Berk 350,00 · Selin 100,00
///   Owed:   Ece 438,34 · Mert 488,33 · Berk 405,00 · Selin 258,33
///   Balances (incl. settlement):
///     Ece +361,66 · Mert -148,33 · Selin -158,33 · Berk -55,00 (sum 0)
///   Suggested transfers:
///     Selin → Ece 158,33 · Mert → Ece 148,33 · Berk → Ece 55,00
///
/// Selin'in Doğum Günü (event-3): Pasta ₺1.200 (Selin; Selin, Ece, Berk),
///   Süsleme ₺450 (Ece; Ece, Selin) → Selin +575, Ece -175, Berk -400.
///
/// Ev Partisi (event-5): Pizza ₺900 (Mert), Buz ve içecek ₺300 (Ece), both
///   equal among Ece, Mert, Berk; settled by Berk → Mert ₺400 and
///   Ece → Mert ₺100, so every balance is zero.
///
/// Abant Kampı and Film Gecesi have no expenses.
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
