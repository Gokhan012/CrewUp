import '../../../core/money.dart';

enum EventCategory { picnic, camp, birthday, houseParty, movieNight, other }

enum EventStatus { planned, finished }

class Event {
  const Event({
    required this.id,
    required this.ownerId,
    required this.title,
    this.description,
    this.location,
    required this.category,
    required this.inviteCode,
    required this.createdAt,
    this.status = EventStatus.planned,
    this.finishedAt,
    this.chosenOptionId,
    this.chosenTime,
    this.budgetPerPerson,
  }) : assert(
         (chosenOptionId == null) == (chosenTime == null),
         'chosenOptionId and chosenTime are set or cleared together',
       );

  final String id;
  final String ownerId;
  final String title;
  final String? description;
  final String? location;
  final EventCategory category;
  final String inviteCode;
  final DateTime createdAt;
  final EventStatus status;

  final DateTime? finishedAt;

  final String? chosenOptionId;

  final DateTime? chosenTime;

  final Money? budgetPerPerson;

  bool isOwnedBy(String userId) => ownerId == userId;

  EventStatus effectiveStatus(DateTime now) {
    if (status == EventStatus.finished) return EventStatus.finished;
    final time = chosenTime;
    if (time != null && time.add(const Duration(days: 1)).isBefore(now)) {
      return EventStatus.finished;
    }
    return EventStatus.planned;
  }

  bool isFinished(DateTime now) => effectiveStatus(now) == EventStatus.finished;

  DateTime? finishedTime(DateTime now) {
    if (!isFinished(now)) return null;
    final byTime = chosenTime?.add(const Duration(days: 1));
    if (status == EventStatus.finished) {
      return finishedAt ?? byTime ?? createdAt;
    }
    return byTime;
  }

  Event copyWith({
    String? title,
    String? Function()? description,
    String? Function()? location,
    EventCategory? category,
    EventStatus? status,
    DateTime? Function()? finishedAt,
    String? Function()? chosenOptionId,
    DateTime? Function()? chosenTime,
    Money? Function()? budgetPerPerson,
  }) => Event(
    id: id,
    ownerId: ownerId,
    title: title ?? this.title,
    description: description != null ? description() : this.description,
    location: location != null ? location() : this.location,
    category: category ?? this.category,
    inviteCode: inviteCode,
    createdAt: createdAt,
    status: status ?? this.status,
    finishedAt: finishedAt != null ? finishedAt() : this.finishedAt,
    chosenOptionId: chosenOptionId != null
        ? chosenOptionId()
        : this.chosenOptionId,
    chosenTime: chosenTime != null ? chosenTime() : this.chosenTime,
    budgetPerPerson: budgetPerPerson != null
        ? budgetPerPerson()
        : this.budgetPerPerson,
  );

  @override
  bool operator ==(Object other) =>
      other is Event &&
      other.id == id &&
      other.ownerId == ownerId &&
      other.title == title &&
      other.description == description &&
      other.location == location &&
      other.category == category &&
      other.inviteCode == inviteCode &&
      other.createdAt == createdAt &&
      other.status == status &&
      other.finishedAt == finishedAt &&
      other.chosenOptionId == chosenOptionId &&
      other.chosenTime == chosenTime &&
      other.budgetPerPerson == budgetPerPerson;

  @override
  int get hashCode => Object.hash(
    id,
    ownerId,
    title,
    description,
    location,
    category,
    inviteCode,
    createdAt,
    status,
    finishedAt,
    chosenOptionId,
    chosenTime,
    budgetPerPerson,
  );

  @override
  String toString() => 'Event($id, $title, $inviteCode)';
}

int compareByUpcoming(Event a, Event b) {
  final at = a.chosenTime;
  final bt = b.chosenTime;
  if (at != null && bt != null) {
    final byTime = at.compareTo(bt);
    if (byTime != 0) return byTime;
  } else if (at != null) {
    return -1;
  } else if (bt != null) {
    return 1;
  }
  return a.createdAt.compareTo(b.createdAt);
}
