import 'package:intl/intl.dart';

/// An amount of Turkish lira in integer kuruş (1 TL = 100 kuruş). Never a
/// double. Stored as `bigint` kuruş in Postgres.
class Money implements Comparable<Money> {
  const Money(this.kurus);

  const Money.lira(int lira) : kurus = lira * 100;

  static const zero = Money(0);

  final int kurus;

  Money operator +(Money other) => Money(kurus + other.kurus);
  Money operator -(Money other) => Money(kurus - other.kurus);
  Money operator *(int factor) => Money(kurus * factor);
  Money operator -() => Money(-kurus);

  bool operator <(Money other) => kurus < other.kurus;
  bool operator <=(Money other) => kurus <= other.kurus;
  bool operator >(Money other) => kurus > other.kurus;
  bool operator >=(Money other) => kurus >= other.kurus;

  Money abs() => Money(kurus.abs());

  bool get isZero => kurus == 0;
  bool get isNegative => kurus < 0;

  @override
  int compareTo(Money other) => kurus.compareTo(other.kurus);

  @override
  bool operator ==(Object other) => other is Money && other.kurus == kurus;

  @override
  int get hashCode => kurus.hashCode;

  static final _grouping = NumberFormat('#,##0', 'tr_TR');

  /// "₺1.234,50"; whole amounts without decimals ("₺450") unless
  /// [alwaysCents] ("₺450,00"); negatives as "-₺12,30".
  String format({bool alwaysCents = false}) {
    final sign = kurus < 0 ? '-' : '';
    final abs = kurus.abs();
    final lira = _grouping.format(abs ~/ 100);
    final cents = abs % 100;
    final decimals = cents == 0 && !alwaysCents
        ? ''
        : ',${cents.toString().padLeft(2, '0')}';
    return '$sign₺$lira$decimals';
  }

  /// Like [format] with an explicit "+" for positive amounts: "+₺12,30".
  String formatSigned({bool alwaysCents = false}) {
    final text = format(alwaysCents: alwaysCents);
    return kurus > 0 ? '+$text' : text;
  }

  /// Plain input text for a form field: "1234,5" → "1234,50", whole → "450".
  String toInput() {
    final cents = kurus.abs() % 100;
    final lira = kurus.abs() ~/ 100;
    final sign = kurus < 0 ? '-' : '';
    return cents == 0
        ? '$sign$lira'
        : '$sign$lira,${cents.toString().padLeft(2, '0')}';
  }

  // Digits, optional "." thousands groups, optional "," with 1-2 decimals.
  static final _input = RegExp(r'^(\d{1,3}(?:\.\d{3})+|\d+)(?:,(\d{1,2}))?$');

  /// Up to 1 billion lira, far below the int range.
  static const _maxLiraDigits = 10;

  // Keyboards that only offer a dot: "12.5" / "12.50" (one dot, 1-2 digits
  // after it, no comma) means decimals, not thousands.
  static final _dotDecimal = RegExp(r'^(\d+)\.(\d{1,2})$');

  /// Parses user input such as "450", "450,5", "450,50", "1.234,50" or
  /// "12.5". Returns null for negatives, more than 2 decimals or anything
  /// else.
  static Money? tryParse(String input) {
    final text = input.trim();
    final match = _dotDecimal.firstMatch(text) ?? _input.firstMatch(text);
    if (match == null) return null;
    final liraText = match.group(1)!.replaceAll('.', '');
    if (liraText.length > _maxLiraDigits) return null;
    final decimals = (match.group(2) ?? '').padRight(2, '0');
    return Money(int.parse(liraText) * 100 + int.parse(decimals));
  }

  @override
  String toString() => 'Money($kurus)';
}
