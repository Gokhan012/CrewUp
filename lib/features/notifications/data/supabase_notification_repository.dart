import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/supabase_realtime.dart';
import '../domain/app_notification.dart';
import '../domain/notification_failure.dart';
import 'notification_repository.dart';
import 'notification_rows.dart';
import 'supabase_notification_errors.dart';

class SupabaseNotificationRepository implements NotificationRepository {
  SupabaseNotificationRepository(this._client);

  final SupabaseClient _client;

  static const _limit = 200;

  Future<T> _guard<T>(String operation, Future<T> Function() action) async {
    try {
      return await action();
    } catch (error, stack) {
      AppLogger.error('NOTIFICATIONS', operation, error, stack);
      throw mapNotificationError(error);
    }
  }

  Stream<T> _watch<T>(String name, String userId, Future<T> Function() fetch) =>
      realtimeQuery(
        client: _client,
        name: name,
        fetch: () => _guard('notifications.watch', fetch),
        listen: (channel, refresh) => channel.onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'recipient_id',
            value: userId,
          ),
          callback: (_) => refresh(),
        ),
      );

  @override
  Stream<List<AppNotification>> watchMyNotifications(String userId) =>
      _watch('notifications', userId, () async {
        final rows = await _client
            .from('notifications')
            .select()
            .eq('recipient_id', userId)
            .order('created_at', ascending: false)
            .order('id', ascending: false)
            .limit(_limit);
        return [for (final row in rows) ?NotificationRows.notification(row)];
      });

  @override
  Stream<int> watchUnreadCount(String userId) => _watch(
    'notifications-unread',
    userId,
    () => _client
        .from('notifications')
        .count()
        .eq('recipient_id', userId)
        .isFilter('read_at', null),
  );

  String get _now => DateTime.now().toUtc().toIso8601String();

  @override
  Future<void> markRead(String notificationId, {required String userId}) =>
      _guard('notifications.markRead', () async {
        await _client
            .from('notifications')
            .update({'read_at': _now})
            .eq('id', notificationId)
            .eq('recipient_id', userId)
            .isFilter('read_at', null);
      });

  @override
  Future<void> markAllRead({required String userId}) =>
      _guard('notifications.markAllRead', () async {
        await _client
            .from('notifications')
            .update({'read_at': _now})
            .eq('recipient_id', userId)
            .isFilter('read_at', null);
      });

  @override
  Future<void> delete(String notificationId, {required String userId}) =>
      _guard('notifications.delete', () async {
        final rows = await _client
            .from('notifications')
            .delete()
            .eq('id', notificationId)
            .eq('recipient_id', userId)
            .select('id');
        if (rows.isEmpty) throw const NotificationNotFound();
      });
}
