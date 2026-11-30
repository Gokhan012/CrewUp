class TimeOption {
  TimeOption({
    required this.id,
    required this.eventId,
    required DateTime startsAt,
    required this.createdBy,
    required this.createdAt,
  }) : startsAt = toMinute(startsAt);

  final String id;
  final String eventId;

  final DateTime startsAt;
  final String createdBy;
  final DateTime createdAt;

  static DateTime toMinute(DateTime t) =>
      DateTime(t.year, t.month, t.day, t.hour, t.minute);

  @override
  bool operator ==(Object other) =>
      other is TimeOption &&
      other.id == id &&
      other.eventId == eventId &&
      other.startsAt == startsAt &&
      other.createdBy == createdBy &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(id, eventId, startsAt, createdBy, createdAt);

  @override
  String toString() => 'TimeOption($id, $startsAt)';
}

class TimeVote {
  const TimeVote({
    required this.optionId,
    required this.userId,
    required this.createdAt,
  });

  final String optionId;
  final String userId;
  final DateTime createdAt;

  @override
  bool operator ==(Object other) =>
      other is TimeVote &&
      other.optionId == optionId &&
      other.userId == userId &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(optionId, userId, createdAt);
}
