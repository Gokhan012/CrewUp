enum DayPart { morning, afternoon, evening }

DayPart dayPartOf(DateTime time) {
  final hour = time.hour;
  if (hour >= 5 && hour < 12) return DayPart.morning;
  if (hour >= 12 && hour < 18) return DayPart.afternoon;
  return DayPart.evening;
}
