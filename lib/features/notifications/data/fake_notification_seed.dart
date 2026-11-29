import '../domain/app_notification.dart';

// Seeded users from fake_auth_seed.dart.
const _ece = 'user-1';
const _mert = 'user-2';
const _selin = 'user-3';
const _berk = 'user-4';

/// 5-6 notifications per seeded user relative to [now], consistent with
/// the event, task, expense and photo seeds (no real mutations behind
/// them). Mixed read/unread over today, yesterday, this week and older.
List<AppNotification> fakeSeedNotifications(DateTime now) {
  final list = <AppNotification>[];
  var n = 0;
  void add(
    String recipient,
    String eventId,
    NotificationType type,
    String? actor,
    Duration ago, {
    bool read = false,
    Map<String, Object> params = const {},
  }) {
    final createdAt = now.subtract(ago);
    list.add(
      AppNotification(
        id: 'notification-${++n}',
        recipientId: recipient,
        eventId: eventId,
        type: type,
        actorId: actor,
        params: params,
        createdAt: createdAt,
        readAt: read ? createdAt.add(const Duration(minutes: 30)) : null,
      ),
    );
  }

  const m = Duration(minutes: 1);
  const h = Duration(hours: 1);
  const d = Duration(days: 1);
  const p = NotificationParams.photoIds;

  // Ece: owner of Belgrad Ormanı Pikniği.
  add(
    _ece,
    'event-1',
    NotificationType.taskClaimed,
    _berk,
    h * 2,
    params: {NotificationParams.taskTitle: 'Ayran ve su'},
  );
  add(
    _ece,
    'event-1',
    NotificationType.photosAdded,
    _mert,
    h * 22,
    params: {NotificationParams.count: 3, p: 'photo-1-4,photo-1-5,photo-1-6'},
  );
  add(_ece, 'event-5', NotificationType.eventFinished, _mert, d * 2);
  add(
    _ece,
    'event-1',
    NotificationType.settlementRecorded,
    _mert,
    d * 3,
    read: true,
    params: {
      NotificationParams.amount: 10000,
      NotificationParams.fromUserId: _mert,
      NotificationParams.toUserId: _ece,
    },
  );
  add(
    _ece,
    'event-1',
    NotificationType.expenseAdded,
    _mert,
    d * 6,
    read: true,
    params: {
      NotificationParams.amount: 24000,
      NotificationParams.expenseTitle: 'Mangal kömürü',
    },
  );
  add(
    _ece,
    'event-1',
    NotificationType.rsvpChanged,
    _mert,
    d * 9,
    read: true,
    params: {NotificationParams.rsvp: 'yes'},
  );

  // Mert: owner of Abant Kampı and Ev Partisi.
  add(
    _mert,
    'event-1',
    NotificationType.photosAdded,
    _ece,
    m * 12,
    params: {NotificationParams.count: 3, p: 'photo-1-1,photo-1-2,photo-1-3'},
  );
  add(
    _mert,
    'event-2',
    NotificationType.rsvpChanged,
    _selin,
    d + h * 2,
    params: {NotificationParams.rsvp: 'yes'},
  );
  add(
    _mert,
    'event-2',
    NotificationType.taskClaimed,
    _selin,
    d * 3,
    read: true,
    params: {NotificationParams.taskTitle: 'Su'},
  );
  add(
    _mert,
    'event-1',
    NotificationType.expenseAdded,
    _berk,
    d * 5,
    read: true,
    params: {
      NotificationParams.amount: 35000,
      NotificationParams.expenseTitle: 'İçecekler',
    },
  );
  add(
    _mert,
    'event-5',
    NotificationType.settlementRecorded,
    _berk,
    d * 8,
    read: true,
    params: {
      NotificationParams.amount: 40000,
      NotificationParams.fromUserId: _berk,
      NotificationParams.toUserId: _mert,
    },
  );

  // Selin: owner of Selin'in Doğum Günü.
  add(
    _selin,
    'event-1',
    NotificationType.photosAdded,
    _ece,
    m * 12,
    params: {NotificationParams.count: 3, p: 'photo-1-1,photo-1-2,photo-1-3'},
  );
  add(
    _selin,
    'event-3',
    NotificationType.expenseAdded,
    _ece,
    d * 2,
    params: {
      NotificationParams.amount: 45000,
      NotificationParams.expenseTitle: 'Süsleme',
    },
  );
  add(
    _selin,
    'event-3',
    NotificationType.taskClaimed,
    _ece,
    d * 4,
    read: true,
    params: {NotificationParams.taskTitle: 'Süsleme ve balon'},
  );
  add(
    _selin,
    'event-3',
    NotificationType.rsvpChanged,
    _ece,
    d * 6,
    read: true,
    params: {NotificationParams.rsvp: 'yes'},
  );
  add(
    _selin,
    'event-3',
    NotificationType.memberJoined,
    _berk,
    d * 10,
    read: true,
  );

  // Berk: owner of Film Gecesi.
  add(
    _berk,
    'event-1',
    NotificationType.photosAdded,
    _ece,
    m * 12,
    params: {NotificationParams.count: 3, p: 'photo-1-1,photo-1-2,photo-1-3'},
  );
  add(
    _berk,
    'event-4',
    NotificationType.rsvpChanged,
    _ece,
    d + h * 5,
    read: true,
    params: {NotificationParams.rsvp: 'maybe'},
  );
  add(_berk, 'event-5', NotificationType.eventFinished, _mert, d * 2);
  add(
    _berk,
    'event-1',
    NotificationType.timeChosen,
    _ece,
    d * 5,
    read: true,
    params: {
      NotificationParams.time: DateTime(
        now.year,
        now.month,
        now.day,
      ).add(const Duration(days: 4, hours: 11)).toIso8601String(),
    },
  );
  add(
    _berk,
    'event-3',
    NotificationType.expenseAdded,
    _selin,
    d * 8,
    read: true,
    params: {
      NotificationParams.amount: 120000,
      NotificationParams.expenseTitle: 'Pasta',
    },
  );

  return list;
}
