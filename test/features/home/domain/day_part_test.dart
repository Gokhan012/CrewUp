import 'package:etkinlik_organizatoru/features/home/domain/day_part.dart';
import 'package:etkinlik_organizatoru/features/home/presentation/home_strings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  DayPart at(int hour, [int minute = 0]) =>
      dayPartOf(DateTime(2026, 11, 23, hour, minute));

  test('boundaries', () {
    expect(at(4, 59), DayPart.evening);
    expect(at(5), DayPart.morning);
    expect(at(11, 59), DayPart.morning);
    expect(at(12), DayPart.afternoon);
    expect(at(17, 59), DayPart.afternoon);
    expect(at(18), DayPart.evening);
    expect(at(23, 59), DayPart.evening);
    expect(at(0), DayPart.evening);
  });

  test('Turkish greetings', () {
    expect(HomeStrings.greeting(DayPart.morning), 'Günaydın');
    expect(HomeStrings.greeting(DayPart.afternoon), 'İyi günler');
    expect(HomeStrings.greeting(DayPart.evening), 'İyi akşamlar');
  });
}
