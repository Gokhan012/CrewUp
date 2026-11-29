import '../domain/app_notification.dart';

/// My in-app notifications. Every method throws a `NotificationFailure` on
/// error. Only the recipient reads, marks or deletes a row (RLS in the
/// Supabase step); rows are written by triggers, never by the client.
abstract interface class NotificationRepository {
  /// Newest first; updates live.
  Stream<List<AppNotification>> watchMyNotifications(String userId);

  Stream<int> watchUnreadCount(String userId);

  Future<void> markRead(String notificationId, {required String userId});

  Future<void> markAllRead({required String userId});

  Future<void> delete(String notificationId, {required String userId});
}
