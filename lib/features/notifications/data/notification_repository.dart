import '../domain/app_notification.dart';

abstract interface class NotificationRepository {
  Stream<List<AppNotification>> watchMyNotifications(String userId);

  Stream<int> watchUnreadCount(String userId);

  Future<void> markRead(String notificationId, {required String userId});

  Future<void> markAllRead({required String userId});

  Future<void> delete(String notificationId, {required String userId});
}
