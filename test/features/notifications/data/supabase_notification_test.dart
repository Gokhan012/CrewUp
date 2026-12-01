import 'dart:io';

import 'package:etkinlik_organizatoru/features/notifications/data/notification_rows.dart';
import 'package:etkinlik_organizatoru/features/notifications/data/supabase_notification_errors.dart';
import 'package:etkinlik_organizatoru/features/notifications/domain/app_notification.dart';
import 'package:etkinlik_organizatoru/features/notifications/domain/notification_failure.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, dynamic> row(String type, Map<String, dynamic> params) => {
    'id': 'n1',
    'recipient_id': 'u1',
    'event_id': 'e1',
    'type': type,
    'actor_id': null,
    'params': params,
    'created_at': '2026-11-20T07:30:00+00:00',
    'read_at': null,
  };

  test('rows', () {
    final n = NotificationRows.notification(
      row('expenseAdded', {'amount': 10000, 'expenseTitle': 'Kömür'}),
    )!;
    expect(n.type, NotificationType.expenseAdded);
    expect(n.number(NotificationParams.amount), 10000);
    expect(n.text(NotificationParams.expenseTitle), 'Kömür');
    expect(n.actorId, isNull);
    expect(n.isRead, isFalse);
  });

  test('the chosen time is shown in local time', () {
    final n = NotificationRows.notification(
      row('timeChosen', {'time': '2026-11-20T07:30:00Z'}),
    )!;
    expect(
      DateTime.parse(n.text(NotificationParams.time)!),
      DateTime.utc(2026, 11, 20, 7, 30).toLocal(),
    );
  });

  test('unknown types are skipped, odd parameters dropped', () {
    expect(NotificationRows.notification(row('later', {})), isNull);
    expect(NotificationRows.params({'a': true, 'b': 'x', 'time': 'bad'}), {
      'b': 'x',
    });
    expect(NotificationRows.params(null), isEmpty);
  });

  test('every Dart type is allowed by the migration', () {
    final sql = File('supabase/migrations/0005_notifications.sql')
        .readAsStringSync();
    for (final type in NotificationType.values) {
      expect(sql, contains("'${type.name}'"));
    }
  });

  test('errors', () {
    expect(
      mapNotificationError(const SocketException('x')),
      isA<NotificationNetworkFailure>(),
    );
    expect(
      mapNotificationError(const NotificationNotFound()),
      isA<NotificationNotFound>(),
    );
    expect(
      mapNotificationError(StateError('?')),
      isA<UnknownNotificationFailure>(),
    );
  });
}
