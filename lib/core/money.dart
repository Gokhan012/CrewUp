import 'package:intl/intl.dart';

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

  String formatSigned({bool alwaysCents = false}) {
    final text = format(alwaysCents: alwaysCents);
    return kurus > 0 ? '+$text' : text;
  }

  String toInput() {
    final cents = kurus.abs() % 100;
    final lira = kurus.abs() ~/ 100;
    final sign = kurus < 0 ? '-' : '';
    return cents == 0
        ? '$sign$lira'
        : '$sign$lira,${cents.toString().padLeft(2, '0')}';
  }

  static final _input = RegExp(r'^(\d{1,3}(?:\.\d{3})+|\d+)(?:,(\d{1,2}))?$');

  static const _maxLiraDigits = 10;

  static final _dotDecimal = RegExp(r'^(\d+)\.(\d{1,2})$');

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
