import 'dart:async';

import '../../../core/watch_changes.dart';
import '../domain/app_notification.dart';
import '../domain/notification_failure.dart';
import 'fake_notification_store.dart';
import 'notification_repository.dart';

/// In-memory [NotificationRepository] over the shared [store].
class FakeNotificationRepository implements NotificationRepository {
  FakeNotificationRepository({
    required this.store,
    DateTime Function()? clock,
    this.delay = const Duration(milliseconds: 200),
  }) : _now = clock ?? DateTime.now;

  final FakeNotificationStore store;
  final DateTime Function() _now;

  /// Artificial latency on every write.
  final Duration delay;

  List<AppNotification> _mine(String userId) =>
      store.rows.where((n) => n.recipientId == userId).toList()..sort((a, b) {
        final byTime = b.createdAt.compareTo(a.createdAt);
        return byTime != 0 ? byTime : b.id.compareTo(a.id);
      });

  @override
  Stream<List<AppNotification>> watchMyNotifications(String userId) =>
      _watch(() => _mine(userId));

  @override
  Stream<int> watchUnreadCount(String userId) =>
      _watch(() => _mine(userId).where((n) => !n.isRead).length);

  @override
  Future<void> markRead(String notificationId, {required String userId}) async {
    await Future<void>.delayed(delay);
    final row = _own(notificationId, userId);
    if (row.isRead) return;
    store.rows[store.rows.indexOf(row)] = row.markedRead(_now());
    store.notifyChanged();
  }

  @override
  Future<void> markAllRead({required String userId}) async {
    await Future<void>.delayed(delay);
    var changed = false;
    for (var i = 0; i < store.rows.length; i++) {
      final row = store.rows[i];
      if (row.recipientId == userId && !row.isRead) {
        store.rows[i] = row.markedRead(_now());
        changed = true;
      }
    }
    if (changed) store.notifyChanged();
  }

  @override
  Future<void> delete(String notificationId, {required String userId}) async {
    await Future<void>.delayed(delay);
    store.rows.remove(_own(notificationId, userId));
    store.notifyChanged();
  }

  AppNotification _own(String id, String userId) {
    final row =
        store.rows.where((n) => n.id == id).firstOrNull ??
        (throw const NotificationNotFound());
    if (row.recipientId != userId) throw const NotificationRecipientOnly();
    return row;
  }

  /// Emits [read]'s current value on listen and after every change.
  Stream<T> _watch<T>(T Function() read) => watchChanges([store.changes], read);
}
