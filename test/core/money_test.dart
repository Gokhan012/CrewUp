import 'package:etkinlik_organizatoru/core/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('format', () {
    test('Turkish style with ₺, dots and comma', () {
      expect(const Money(123450).format(), '₺1.234,50');
      expect(const Money(45000).format(), '₺450');
      expect(const Money(45005).format(), '₺450,05');
      expect(const Money(5).format(), '₺0,05');
      expect(const Money(0).format(), '₺0');
      expect(const Money(123456789).format(), '₺1.234.567,89');
      expect(const Money(-1230).format(), '-₺12,30');
    });

    test('toInput', () {
      expect(const Money(45000).toInput(), '450');
      expect(const Money(45050).toInput(), '450,50');
      expect(const Money(123405).toInput(), '1234,05');
    });
  });

  group('tryParse', () {
    test('accepted inputs', () {
      expect(Money.tryParse('450'), const Money(45000));
      expect(Money.tryParse('450,5'), const Money(45050));
      expect(Money.tryParse('450,50'), const Money(45050));
      expect(Money.tryParse('450,05'), const Money(45005));
      expect(Money.tryParse('1.234,50'), const Money(123450));
      expect(Money.tryParse('1.234.567'), const Money(123456700));
      expect(Money.tryParse('  0,99 '), const Money(99));
      expect(Money.tryParse('1234,50'), const Money(123450));
    });

    test('a single dot with 1-2 digits after it is a decimal point', () {
      expect(Money.tryParse('12.5'), const Money(1250));
      expect(Money.tryParse('12.50'), const Money(1250));
      expect(Money.tryParse('450.05'), const Money(45005));
      expect(Money.tryParse('1.23'), const Money(123));
      // Three digits after the dot: thousands, as before.
      expect(Money.tryParse('1.234'), const Money(123400));
      expect(Money.tryParse('1.234,50'), const Money(123450));
    });

    test('rejected inputs', () {
      for (final input in [
        '',
        ' ',
        '450,505',
        '-450',
        '12.345.6',
        '12.5.0',
        '.5',
        '12.',
        '1.2,50',
        '1.2345',
        '12.34,5',
        '450,',
        ',50',
        '4 50',
        '₺450',
        'abc',
        '1e3',
        '99999999999',
      ]) {
        expect(Money.tryParse(input), isNull, reason: input);
      }
    });

    test('round trip', () {
      for (final kurus in [0, 5, 99, 100, 45050, 123450, 100000000]) {
        expect(Money.tryParse(Money(kurus).toInput()), Money(kurus));
      }
    });
  });

  test('formatSigned and comparisons', () {
    expect(const Money(1230).formatSigned(), '+₺12,30');
    expect(const Money(-1230).formatSigned(), '-₺12,30');
    expect(const Money(0).formatSigned(), '₺0');
    expect(const Money(12000).format(alwaysCents: true), '₺120,00');
    expect(const Money(0).format(alwaysCents: true), '₺0,00');
    expect(const Money(-8000).formatSigned(alwaysCents: true), '-₺80,00');
    expect(const Money(5).formatSigned(alwaysCents: true), '+₺0,05');
    expect(const Money(5) < const Money(6), isTrue);
    expect(const Money(6) >= const Money(6), isTrue);
    expect(const Money(-7).abs(), const Money(7));
  });

  test('arithmetic stays in kuruş', () {
    expect(const Money(150) + const Money(250), const Money(400));
    expect(const Money(150) - const Money(250), const Money(-100));
    expect(const Money(60000) * 3, const Money(180000));
    expect(const Money.lira(450), const Money(45000));
  });
}
