/// Part of the day, used for the greeting on the home screen.
enum DayPart { morning, afternoon, evening }

/// 05:00–11:59 morning, 12:00–17:59 afternoon, 18:00–04:59 evening.
DayPart dayPartOf(DateTime time) {
  final hour = time.hour;
  if (hour >= 5 && hour < 12) return DayPart.morning;
  if (hour >= 12 && hour < 18) return DayPart.afternoon;
  return DayPart.evening;
}
