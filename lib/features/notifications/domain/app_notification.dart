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

enum NotificationGroup { events, memories }

extension NotificationTypeGroup on NotificationType {
  NotificationGroup get group => this == NotificationType.photosAdded
      ? NotificationGroup.memories
      : NotificationGroup.events;
}

abstract final class NotificationParams {
  static const rsvp = 'rsvp';

  static const time = 'time';
  static const taskTitle = 'taskTitle';
  static const expenseTitle = 'expenseTitle';

  static const amount = 'amount';
  static const fromUserId = 'fromUserId';
  static const toUserId = 'toUserId';

  static const count = 'count';

  static const photoIds = 'photoIds';
}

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

NotificationDay notificationDay(DateTime time, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  if (!time.isBefore(today)) return NotificationDay.today;
  final yesterday = DateTime(now.year, now.month, now.day - 1);
  if (!time.isBefore(yesterday)) return NotificationDay.yesterday;
  final weekStart = DateTime(now.year, now.month, now.day - 7);
  if (!time.isBefore(weekStart)) return NotificationDay.thisWeek;
  return NotificationDay.older;
}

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
