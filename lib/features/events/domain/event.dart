import '../../../core/money.dart';

/// Kind of event. Stored as its [name] in the future `events.category` column.
enum EventCategory { picnic, camp, birthday, houseParty, movieNight, other }

enum EventStatus { planned, finished }

/// An event. Maps 1:1 to a row of the future `events` table
/// (id, owner_id, title, description, location, category, invite_code,
/// created_at, status, finished_at, chosen_option_id, chosen_time,
/// budget_per_person).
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

  /// When the owner marked it finished; null otherwise.
  final DateTime? finishedAt;

  /// The poll option the owner picked; null while the time is being voted.
  final String? chosenOptionId;

  /// Start time of [chosenOptionId]; set and cleared together with it.
  final DateTime? chosenTime;

  /// Estimated budget per person (kuruş); null when not set.
  final Money? budgetPerPerson;

  bool isOwnedBy(String userId) => ownerId == userId;

  /// Finished if the owner marked it ([status]) or the chosen time plus one
  /// day is in the past; otherwise planned.
  EventStatus effectiveStatus(DateTime now) {
    if (status == EventStatus.finished) return EventStatus.finished;
    final time = chosenTime;
    if (time != null && time.add(const Duration(days: 1)).isBefore(now)) {
      return EventStatus.finished;
    }
    return EventStatus.planned;
  }

  bool isFinished(DateTime now) => effectiveStatus(now) == EventStatus.finished;

  /// When the event became finished: the owner's mark, else the chosen
  /// time + 1 day; null while it is planned at [now].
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

/// Upcoming order: events with a chosen time first (earliest first), then
/// events without a time (oldest first).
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
