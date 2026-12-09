import 'dart:async';
import 'dart:io';

import 'package:etkinlik_organizatoru/core/money.dart';
import 'package:etkinlik_organizatoru/features/expenses/data/receipt_scanner.dart';
import 'package:etkinlik_organizatoru/features/expenses/domain/receipt_scan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('CloudReceiptScanner.parse', () {
    test('reads merchant and kuruş', () {
      final scan = CloudReceiptScanner.parse({
        'merchant': ' Migros ',
        'total_kurus': 10410,
      });
      expect(scan.merchant, 'Migros');
      expect(scan.total, const Money(10410));
    });

    test('nulls and out-of-range values are dropped', () {
      expect(
        CloudReceiptScanner.parse({'merchant': null, 'total_kurus': 200000000})
            .isEmpty,
        isTrue,
      );
      expect(
        CloudReceiptScanner.parse({'merchant': 'A', 'total_kurus': 0}).isEmpty,
        isTrue,
      );
      expect(
        CloudReceiptScanner.parse({'merchant': 'Kafe', 'total_kurus': '450'})
            .total,
        isNull,
      );
    });

    test('anything but a JSON object is an error', () {
      expect(() => CloudReceiptScanner.parse('oops'), throwsFormatException);
    });
  });

  group('CloudReceiptScanner.errorOf', () {
    test('429 from the function means the daily quota is used up', () {
      expect(
        CloudReceiptScanner.errorOf(const FunctionException(status: 429)),
        ReceiptScanError.quota,
      );
    });

    test('503 from the function means every model was busy', () {
      expect(
        CloudReceiptScanner.errorOf(const FunctionException(status: 503)),
        ReceiptScanError.busy,
      );
    });

    test('other function errors and bad responses are failures', () {
      expect(
        CloudReceiptScanner.errorOf(const FunctionException(status: 502)),
        ReceiptScanError.failed,
      );
      expect(
        CloudReceiptScanner.errorOf(const FormatException('x')),
        ReceiptScanError.failed,
      );
    });

    test('a timeout means the service was too slow', () {
      expect(
        CloudReceiptScanner.errorOf(TimeoutException('slow')),
        ReceiptScanError.busy,
      );
    });

    test('socket errors are connection problems', () {
      expect(
        CloudReceiptScanner.errorOf(const SocketException('offline')),
        ReceiptScanError.network,
      );
    });
  });

  test('a cancelled photo sends nothing', () async {
    final scanner = CloudReceiptScanner(
      SupabaseClient('http://localhost:1', 'test-key'),
      pick: (_) async => null,
    );
    expect(await scanner.scan(ReceiptSource.camera), isNull);
  });
}
