import 'package:etkinlik_organizatoru/app/routes.dart';
import 'package:etkinlik_organizatoru/core/money.dart';
import 'package:etkinlik_organizatoru/core/widgets/gradient_button.dart';
import 'package:etkinlik_organizatoru/features/events/presentation/events_strings.dart';
import 'package:etkinlik_organizatoru/features/expenses/presentation/expenses_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/test_app.dart';

// Seeded users.
const ece = 'user-1';
const mert = 'user-2';
const selin = 'user-3';
const berk = 'user-4';

String m(int kurus) => ExpensesStrings.money(Money(kurus));

Finder _button(String label) => find.widgetWithText(GradientButton, label);
Finder _field(String hint) => find.widgetWithText(TextFormField, hint);
Finder _inKey(String key, Finder finder) =>
    find.descendant(of: find.byKey(ValueKey(key)), matching: finder);

bool _saveEnabled(WidgetTester tester) =>
    tester.widget<GradientButton>(_button(ExpensesStrings.add)).onPressed !=
    null;

void main() {
  testWidgets('equal expense updates total, my balance and Bakiyeler', (
    tester,
  ) async {
    // "Abant Kampı" (event-2, owner Mert): Selin yes, Berk maybe, Ece
    // pending; no expenses yet.
    await pumpTestApp(tester, signedInAs: 'mert@ornek.com');
    await pushRoute(tester, AppRoutes.event('event-2'));
    expect(find.text(ExpensesStrings.noExpenses), findsOneWidget);

    await tapVisible(tester, find.text(ExpensesStrings.title));
    await tapVisible(tester, find.text(ExpensesStrings.addExpense));
    await tester.enterText(_field(ExpensesStrings.titleHint), 'Benzin');
    await tester.enterText(_field(ExpensesStrings.amountHint), '300');
    await tester.pumpAndSettle();
    // Default participants: Mert, Selin, Berk (not the pending Ece).
    expect(find.text(m(10000)), findsNWidgets(3));
    await tapVisible(tester, _button(ExpensesStrings.add));

    expect(
      find.text(ExpensesStrings.total(const Money.lira(300))),
      findsOneWidget,
    );
    expect(find.text(ExpensesStrings.paidBy('Mert')), findsOneWidget);
    expect(find.text(ExpensesStrings.equalAmong(3)), findsNothing);
    expect(find.textContaining(ExpensesStrings.equalAmong(3)), findsOneWidget);

    await tapVisible(tester, find.text(ExpensesStrings.tabBalances));
    expect(_inKey('balance-$mert', find.text('+₺200,00')), findsOneWidget);
    expect(_inKey('balance-$selin', find.text('-₺100,00')), findsOneWidget);
    expect(_inKey('balance-$berk', find.text('-₺100,00')), findsOneWidget);
    expect(_inKey('balance-$ece', find.text('₺0,00')), findsOneWidget);

    await tapVisible(tester, find.byType(BackButton));
    expect(
      find.text(ExpensesStrings.total(const Money.lira(300))),
      findsOneWidget,
    );
    expect(find.text('₺200,00 alacaklısın'), findsOneWidget);
  });

  testWidgets('custom split: save stays disabled until "Kalan" is zero', (
    tester,
  ) async {
    await pumpTestApp(tester, signedInAs: 'mert@ornek.com');
    await pushRoute(tester, AppRoutes.eventExpenses('event-2'));
    await tapVisible(tester, find.text(ExpensesStrings.addExpense));

    await tester.enterText(_field(ExpensesStrings.titleHint), 'Kamp alanı');
    await tester.enterText(_field(ExpensesStrings.amountHint), '300');
    await tapVisible(tester, find.text(ExpensesStrings.custom));
    expect(
      find.text(ExpensesStrings.remaining(const Money.lira(300))),
      findsOneWidget,
    );
    expect(_saveEnabled(tester), isFalse);

    await tester.enterText(find.byKey(const Key('share-$mert')), '100');
    await tester.enterText(find.byKey(const Key('share-$selin')), '100');
    await tester.pumpAndSettle();
    expect(
      find.text(ExpensesStrings.remaining(const Money.lira(100))),
      findsOneWidget,
    );
    expect(_saveEnabled(tester), isFalse);

    await tester.enterText(find.byKey(const Key('share-$berk')), '150');
    await tester.pumpAndSettle();
    expect(
      find.text(ExpensesStrings.remaining(const Money.lira(-50))),
      findsOneWidget,
    );
    expect(_saveEnabled(tester), isFalse);

    await tester.enterText(find.byKey(const Key('share-$berk')), '100');
    await tester.pumpAndSettle();
    expect(find.text(ExpensesStrings.remaining(Money.zero)), findsOneWidget);
    expect(_saveEnabled(tester), isTrue);

    // "Eşit dağıt" fills the fields and keeps it valid.
    await tester.enterText(_field(ExpensesStrings.amountHint), '100');
    await tapVisible(tester, find.text(ExpensesStrings.distribute));
    expect(find.text(ExpensesStrings.remaining(Money.zero)), findsOneWidget);
    expect(_saveEnabled(tester), isTrue);
    await tapVisible(tester, _button(ExpensesStrings.add));
    expect(find.text(ExpensesStrings.customSplit), findsNothing);
    expect(find.textContaining(ExpensesStrings.customSplit), findsOneWidget);
  });

  testWidgets('"Ödendi" as the debtor: partial, then full', (tester) async {
    // Belgrad Ormanı Pikniği: Mert → Ece ₺148,33 is suggested.
    await pumpTestApp(tester, signedInAs: 'mert@ornek.com');
    await pushRoute(tester, AppRoutes.eventExpenses('event-1'));
    await tapVisible(tester, find.text(ExpensesStrings.tabPayments));
    const key = 'transfer-$mert-$ece';
    expect(_inKey(key, find.text('Mert → Ece · ${m(14833)}')), findsOneWidget);

    await tapVisible(tester, _inKey(key, find.text(ExpensesStrings.markPaid)));
    expect(find.widgetWithText(TextFormField, '148,33'), findsOneWidget);
    // More than suggested is rejected.
    await tester.enterText(find.widgetWithText(TextFormField, '148,33'), '200');
    await tapVisible(tester, _button(ExpensesStrings.save));
    expect(
      find.text(ExpensesStrings.paymentTooLarge(const Money(14833))),
      findsOneWidget,
    );
    await tester.enterText(find.widgetWithText(TextFormField, '200'), '48,33');
    await tapVisible(tester, _button(ExpensesStrings.save));

    expect(_inKey(key, find.text('Mert → Ece · ${m(10000)}')), findsOneWidget);
    expect(find.text('Mert → Ece · ${m(4833)}'), findsOneWidget);

    await tapVisible(tester, _inKey(key, find.text(ExpensesStrings.markPaid)));
    await tapVisible(tester, _button(ExpensesStrings.save));
    expect(find.byKey(const ValueKey(key)), findsNothing);
    // History: the seeded ₺100 and both new payments.
    expect(find.text('Mert → Ece · ${m(10000)}'), findsNWidgets(2));
  });

  testWidgets('a member who is not involved sees no "Ödendi"', (tester) async {
    // Selin'in Doğum Günü: Berk → Selin and Ece → Selin; Mert is at zero.
    await pumpTestApp(tester, signedInAs: 'mert@ornek.com');
    await pushRoute(tester, AppRoutes.eventExpenses('event-3'));
    await tapVisible(tester, find.text(ExpensesStrings.tabPayments));

    expect(find.text('Berk → Selin · ${m(40000)}'), findsOneWidget);
    expect(find.text('Ece → Selin · ${m(17500)}'), findsOneWidget);
    expect(find.text(ExpensesStrings.markPaid), findsNothing);
    // Mert answered "no": he can't add expenses either.
    expect(find.text(ExpensesStrings.addExpense), findsNothing);
  });

  testWidgets('Ev Partisi: everything settled', (tester) async {
    await pumpTestApp(tester, signedInAs: 'ece@ornek.com');
    await pushRoute(tester, AppRoutes.event('event-5'));
    expect(find.text(ExpensesStrings.settled), findsOneWidget);
    await tapVisible(tester, find.text(ExpensesStrings.title));
    await tapVisible(tester, find.text(ExpensesStrings.tabPayments));
    expect(find.text(ExpensesStrings.allSettled), findsOneWidget);
  });

  testWidgets('leaving with a non-zero balance shows the Turkish message', (
    tester,
  ) async {
    // Selin owes ₺158,33 in Belgrad Ormanı Pikniği.
    await pumpTestApp(tester, signedInAs: 'selin@ornek.com');
    await pushRoute(tester, AppRoutes.event('event-1'));
    await tapVisible(tester, find.byTooltip(EventsStrings.menu));
    await tapVisible(tester, find.text(EventsStrings.leave));
    await tapVisible(
      tester,
      find.widgetWithText(TextButton, EventsStrings.leave),
    );

    expect(
      find.text('Bakiyen sıfırlanmadan etkinlikten ayrılamazsın.'),
      findsOneWidget,
    );
    expect(find.text('Belgrad Ormanı Pikniği'), findsOneWidget);
  });
}
