import 'package:etkinlik_organizatoru/core/formatters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('tr_TR'));

  test('event time in Turkish: "19 Eyl, Cmt • 11:00"', () {
    expect(formatEventTime(DateTime(2026, 9, 19, 11)), '19 Eyl, Cmt • 11:00');
    expect(formatEventTime(DateTime(2026, 12, 6, 9, 5)), '6 Ara, Paz • 09:05');
    expect(
      formatEventTime(DateTime(2026, 8, 24, 21, 30)),
      '24 Ağu, Pzt • 21:30',
    );
  });

  test('short date', () {
    expect(formatShortDate(DateTime(2026, 11, 23, 22)), '23 Kas');
  });
}
