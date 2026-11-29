import 'package:etkinlik_organizatoru/core/relative_time.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('tr_TR'));

  final now = DateTime(2026, 11, 23, 12);
  String ago(Duration d) => relativeTime(now.subtract(d), now);

  test('boundaries', () {
    expect(ago(Duration.zero), 'az önce');
    expect(ago(const Duration(seconds: 59)), 'az önce');
    expect(ago(const Duration(minutes: 1)), '1 dk önce');
    expect(ago(const Duration(minutes: 12)), '12 dk önce');
    expect(ago(const Duration(minutes: 59, seconds: 59)), '59 dk önce');
    expect(ago(const Duration(hours: 1)), '1 sa önce');
    expect(ago(const Duration(hours: 22)), '22 sa önce');
    expect(ago(const Duration(hours: 23, minutes: 59)), '23 sa önce');
    expect(ago(const Duration(days: 1)), '1 gün önce');
    expect(ago(const Duration(days: 6, hours: 23)), '6 gün önce');
    expect(ago(const Duration(days: 7)), '16 Kas');
    expect(relativeTime(DateTime(2026, 9, 20, 18), now), '20 Eyl');
  });

  test('future times read as "az önce"', () {
    expect(relativeTime(now.add(const Duration(minutes: 5)), now), 'az önce');
  });
}
