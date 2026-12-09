import 'package:etkinlik_organizatoru/app/routes.dart';
import 'package:etkinlik_organizatoru/core/money.dart';
import 'package:etkinlik_organizatoru/core/widgets/gradient_button.dart';
import 'package:etkinlik_organizatoru/features/expenses/data/receipt_scanner.dart';
import 'package:etkinlik_organizatoru/features/expenses/domain/receipt_scan.dart';
import 'package:etkinlik_organizatoru/features/expenses/presentation/expenses_providers.dart';
import 'package:etkinlik_organizatoru/features/expenses/presentation/expenses_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/test_app.dart';

class _FakeScanner implements ReceiptScanner {
  _FakeScanner(this.result);

  Object? result;
  final sources = <ReceiptSource>[];

  @override
  Future<ReceiptScan?> scan(ReceiptSource source) async {
    sources.add(source);
    if (result case final Exception error) throw error;
    return result as ReceiptScan?;
  }
}

Finder _field(String hint) => find.widgetWithText(TextFormField, hint);

String _text(WidgetTester tester, String hint) =>
    tester.widget<TextFormField>(_field(hint)).controller!.text;

Future<_FakeScanner> _openForm(WidgetTester tester, Object? result) async {
  final scanner = _FakeScanner(result);
  await pumpTestApp(
    tester,
    signedInAs: 'mert@ornek.com',
    overrides: [receiptScannerProvider.overrideWithValue(scanner)],
  );
  await pushRoute(tester, AppRoutes.eventExpenses('event-2'));
  await tapVisible(tester, find.text(ExpensesStrings.addExpense));
  return scanner;
}

Future<void> _scan(WidgetTester tester, String sourceLabel) async {
  await tapVisible(tester, find.text(ExpensesStrings.scanReceipt));
  await tapVisible(tester, find.text(sourceLabel));
}

void main() {
  testWidgets('a scanned receipt fills title and amount, then saves', (
    tester,
  ) async {
    final scanner = await _openForm(
      tester,
      const ReceiptScan(merchant: 'Migros', total: Money(10410)),
    );
    await _scan(tester, ExpensesStrings.fromCamera);

    expect(scanner.sources, [ReceiptSource.camera]);
    expect(_text(tester, ExpensesStrings.titleHint), 'Migros');
    expect(_text(tester, ExpensesStrings.amountHint), '104,10');
    expect(
      find.text(ExpensesStrings.scanFilled(const Money(10410))),
      findsOneWidget,
    );

    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first)
        .removeCurrentSnackBar();
    await tester.pumpAndSettle();
    await tapVisible(
      tester,
      find.widgetWithText(GradientButton, ExpensesStrings.add),
    );
    expect(
      find.text(ExpensesStrings.total(const Money(10410))),
      findsOneWidget,
    );
  });

  testWidgets('a title the user already typed is kept', (tester) async {
    await _openForm(
      tester,
      const ReceiptScan(merchant: 'Migros', total: Money(5000)),
    );
    await tester.enterText(_field(ExpensesStrings.titleHint), 'Kahvaltılık');
    await _scan(tester, ExpensesStrings.fromGallery);

    expect(_text(tester, ExpensesStrings.titleHint), 'Kahvaltılık');
    expect(_text(tester, ExpensesStrings.amountHint), '50');
  });

  testWidgets('a second receipt replaces the name the first one filled', (
    tester,
  ) async {
    final scanner = await _openForm(
      tester,
      const ReceiptScan(merchant: 'Şok Market', total: Money(42742)),
    );
    await _scan(tester, ExpensesStrings.fromGallery);
    expect(_text(tester, ExpensesStrings.titleHint), 'Şok Market');

    scanner.result = const ReceiptScan(merchant: 'Migros', total: Money(63151));
    await _scan(tester, ExpensesStrings.fromGallery);
    expect(_text(tester, ExpensesStrings.titleHint), 'Migros');
    expect(_text(tester, ExpensesStrings.amountHint), '631,51');

    scanner.result = const ReceiptScan(total: Money(21649));
    await _scan(tester, ExpensesStrings.fromGallery);
    expect(_text(tester, ExpensesStrings.titleHint), '');
    expect(_text(tester, ExpensesStrings.amountHint), '216,49');
  });

  testWidgets('a name the user edited after a scan is kept', (tester) async {
    final scanner = await _openForm(
      tester,
      const ReceiptScan(merchant: 'Şok Market', total: Money(42742)),
    );
    await _scan(tester, ExpensesStrings.fromGallery);
    await tester.enterText(_field(ExpensesStrings.titleHint), 'Şok alışverişi');

    scanner.result = const ReceiptScan(merchant: 'Migros', total: Money(63151));
    await _scan(tester, ExpensesStrings.fromGallery);
    expect(_text(tester, ExpensesStrings.titleHint), 'Şok alışverişi');
    expect(_text(tester, ExpensesStrings.amountHint), '631,51');
  });

  testWidgets('no total found asks for the amount by hand', (tester) async {
    await _openForm(tester, const ReceiptScan(merchant: 'Kafe'));
    await _scan(tester, ExpensesStrings.fromCamera);

    expect(_text(tester, ExpensesStrings.titleHint), 'Kafe');
    expect(_text(tester, ExpensesStrings.amountHint), isEmpty);
    expect(find.text(ExpensesStrings.scanNoTotal), findsOneWidget);
  });

  testWidgets('an unreadable receipt says to retake the photo', (tester) async {
    await _openForm(tester, const ReceiptScan());
    await _scan(tester, ExpensesStrings.fromCamera);
    expect(find.text(ExpensesStrings.scanNothing), findsOneWidget);
  });

  for (final error in ReceiptScanError.values) {
    testWidgets('scan error "${error.name}" explains itself', (tester) async {
      await _openForm(tester, ReceiptScanException(error));
      await _scan(tester, ExpensesStrings.fromCamera);
      expect(find.text(ExpensesStrings.scanError(error)), findsOneWidget);
      expect(find.text(ExpensesStrings.scanReceipt), findsOneWidget);
    });
  }

  testWidgets('an unexpected error is reported as a failure', (tester) async {
    await _openForm(tester, Exception('camera unavailable'));
    await _scan(tester, ExpensesStrings.fromCamera);
    expect(
      find.text(ExpensesStrings.scanError(ReceiptScanError.failed)),
      findsOneWidget,
    );
  });

  testWidgets('no scan button without Supabase', (tester) async {
    await pumpTestApp(tester, signedInAs: 'mert@ornek.com');
    await pushRoute(tester, AppRoutes.eventExpenses('event-2'));
    await tapVisible(tester, find.text(ExpensesStrings.addExpense));
    expect(find.text(ExpensesStrings.titleHint), findsOneWidget);
    expect(find.text(ExpensesStrings.scanReceipt), findsNothing);
  });

  testWidgets('cancelling the photo changes nothing', (tester) async {
    await _openForm(tester, null);
    await _scan(tester, ExpensesStrings.fromGallery);
    expect(_text(tester, ExpensesStrings.amountHint), isEmpty);
    expect(find.byType(SnackBar), findsNothing);
  });
}
