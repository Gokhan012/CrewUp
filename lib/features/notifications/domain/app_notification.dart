enum NotificationType {
  memberJoined,
  rsvpChanged,
  timeChosen,
  timeCleared,
  taskClaimed,
  expenseAdded,
  settlementRecorded,
  eventFinished,
  photosAdded,
}

/// Filter chips: "Etkinlikler" and "Anılar".
enum NotificationGroup { events, memories }

extension NotificationTypeGroup on NotificationType {
  NotificationGroup get group => this == NotificationType.photosAdded
      ? NotificationGroup.memories
      : NotificationGroup.events;
}

/// Keys of [AppNotification.params].
abstract final class NotificationParams {
  /// Rsvp name: yes, maybe, no.
  static const rsvp = 'rsvp';

  /// Chosen time, ISO-8601 local.
  static const time = 'time';
  static const taskTitle = 'taskTitle';
  static const expenseTitle = 'expenseTitle';

  /// Kuruş.
  static const amount = 'amount';
  static const fromUserId = 'fromUserId';
  static const toUserId = 'toUserId';

  /// Number of photos in one upload.
  static const count = 'count';

  /// Comma-separated ids of the uploaded photos.
  static const photoIds = 'photoIds';
}

/// An in-app notification. Maps 1:1 to a row of the future `notifications`
/// table (id, recipient_id, event_id, type, actor_id, params jsonb,
/// created_at, read_at). [params] holds only strings and ints.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.recipientId,
    required this.eventId,
    required this.type,
    this.actorId,
    this.params = const {},
    required this.createdAt,
    this.readAt,
  });

  final String id;
  final String recipientId;
  final String eventId;
  final NotificationType type;
  final String? actorId;
  final Map<String, Object> params;
  final DateTime createdAt;
  final DateTime? readAt;

  bool get isRead => readAt != null;

  String? text(String key) => params[key] as String?;
  int? number(String key) => params[key] as int?;

  AppNotification markedRead(DateTime at) => AppNotification(
    id: id,
    recipientId: recipientId,
    eventId: eventId,
    type: type,
    actorId: actorId,
    params: params,
    createdAt: createdAt,
    readAt: readAt ?? at,
  );

  @override
  String toString() => 'AppNotification($id, $type → $recipientId)';
}

enum NotificationDay { today, yesterday, thisWeek, older }

/// Day group of [time] relative to [now]: same calendar day, the day
/// before, the last 7 days, or older. Future times count as today.
NotificationDay notificationDay(DateTime time, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  if (!time.isBefore(today)) return NotificationDay.today;
  final yesterday = DateTime(now.year, now.month, now.day - 1);
  if (!time.isBefore(yesterday)) return NotificationDay.yesterday;
  final weekStart = DateTime(now.year, now.month, now.day - 7);
  if (!time.isBefore(weekStart)) return NotificationDay.thisWeek;
  return NotificationDay.older;
}

/// Notifications grouped by day (in day order), newest first inside a
/// group; empty groups are left out.
List<(NotificationDay, List<AppNotification>)> groupByDay(
  List<AppNotification> notifications,
  DateTime now,
) {
  final sorted = [...notifications]
    ..sort((a, b) {
      final byTime = b.createdAt.compareTo(a.createdAt);
      return byTime != 0 ? byTime : b.id.compareTo(a.id);
    });
  return [
    for (final day in NotificationDay.values)
      if (sorted.where((n) => notificationDay(n.createdAt, now) == day)
          case final list when list.isNotEmpty)
        (day, list.toList()),
  ];
}
