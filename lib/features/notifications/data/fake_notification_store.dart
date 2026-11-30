import 'dart:async';

import '../domain/app_notification.dart';
import 'fake_notification_seed.dart';

class FakeNotificationStore {
  FakeNotificationStore({DateTime? seedAt}) {
    if (seedAt != null) rows.addAll(fakeSeedNotifications(seedAt));
  }

  final List<AppNotification> rows = [];
  final _changes = StreamController<void>.broadcast();
  int _nextId = 1;

  Stream<void> get changes => _changes.stream;

  void notifyChanged() => _changes.add(null);

  void add({
    required NotificationType type,
    required String eventId,
    required String actorId,
    required List<String> recipients,
    required DateTime createdAt,
    Map<String, Object> params = const {},
  }) {
    if (recipients.isEmpty) return;
    for (final recipient in recipients) {
      rows.add(
        AppNotification(
          id: 'new-notification-${_nextId++}',
          recipientId: recipient,
          eventId: eventId,
          type: type,
          actorId: actorId,
          params: params,
          createdAt: createdAt,
        ),
      );
    }
    notifyChanged();
  }

  void removeEvent(String eventId) {
    final before = rows.length;
    rows.removeWhere((n) => n.eventId == eventId);
    if (rows.length != before) notifyChanged();
  }

  void removeRecipientInEvent(String eventId, String userId) {
    final before = rows.length;
    rows.removeWhere((n) => n.eventId == eventId && n.recipientId == userId);
    if (rows.length != before) notifyChanged();
  }

  void dispose() => _changes.close();
}
