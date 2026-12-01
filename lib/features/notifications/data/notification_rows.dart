import '../domain/app_notification.dart';

abstract final class NotificationRows {
  static DateTime? _time(Object? value) =>
      value == null ? null : DateTime.parse(value as String).toLocal();

  static AppNotification? notification(Map<String, dynamic> row) {
    final type = NotificationType.values
        .where((t) => t.name == row['type'])
        .firstOrNull;
    if (type == null) return null;
    return AppNotification(
      id: row['id'] as String,
      recipientId: row['recipient_id'] as String,
      eventId: row['event_id'] as String,
      type: type,
      actorId: row['actor_id'] as String?,
      params: params(row['params']),
      createdAt: _time(row['created_at'])!,
      readAt: _time(row['read_at']),
    );
  }

  static Map<String, Object> params(Object? json) => {
    if (json is Map<String, dynamic>)
      for (final MapEntry(:key, :value) in json.entries)
        key: ?switch (value) {
          final num number => number.toInt(),
          final String text when key == NotificationParams.time =>
            DateTime.tryParse(text)?.toLocal().toIso8601String(),
          final String text => text,
          _ => null,
        },
  };
}
