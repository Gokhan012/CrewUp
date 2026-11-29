import 'package:etkinlik_organizatoru/features/events/domain/event_member.dart';
import 'package:etkinlik_organizatoru/features/memory_stories/presentation/memory_stories_strings.dart';
import 'package:etkinlik_organizatoru/features/notifications/domain/app_notification.dart';
import 'package:etkinlik_organizatoru/features/notifications/domain/notification_recipients.dart';
import 'package:etkinlik_organizatoru/features/notifications/presentation/notification_text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

const owner = 'a';
final joined = DateTime(2026, 11, 1);

EventMember _m(String id) => EventMember(
  eventId: 'e',
  userId: id,
  role: id == owner ? MemberRole.owner : MemberRole.member,
  rsvp: Rsvp.yes,
  joinedAt: joined,
);

final members = [_m('a'), _m('b'), _m('c'), _m('d')];

AppNotification _n(
  NotificationType type, {
  Map<String, Object> params = const {},
  DateTime? at,
  String id = 'n',
}) => AppNotification(
  id: id,
  recipientId: 'a',
  eventId: 'e',
  type: type,
  actorId: 'b',
  params: params,
  createdAt: at ?? joined,
);

void main() {
  setUpAll(() => initializeDateFormatting('tr_TR'));

  group('recipients', () {
    test('memberJoined and rsvpChanged: the owner, never the actor', () {
      expect(NotificationRecipients.memberJoined(members, 'c'), ['a']);
      expect(NotificationRecipients.rsvpChanged(members, 'c'), ['a']);
      expect(NotificationRecipients.rsvpChanged(members, 'a'), isEmpty);
    });

    test('time chosen / cleared: everyone but the owner', () {
      expect(NotificationRecipients.timeChanged(members, 'a'), ['b', 'c', 'd']);
    });

    test('taskClaimed: owner and creator, deduplicated, minus the actor', () {
      expect(
        NotificationRecipients.taskClaimed(members, 'c', taskCreatorId: 'b'),
        ['a', 'b'],
      );
      expect(
        NotificationRecipients.taskClaimed(members, 'c', taskCreatorId: 'a'),
        ['a'],
      );
      expect(
        NotificationRecipients.taskClaimed(members, 'b', taskCreatorId: 'b'),
        ['a'],
      );
      expect(
        NotificationRecipients.taskClaimed(members, 'a', taskCreatorId: 'a'),
        isEmpty,
      );
      // A creator who left the event isn't notified.
      expect(
        NotificationRecipients.taskClaimed(members, 'c', taskCreatorId: 'x'),
        ['a'],
      );
    });

    test('expenseAdded: only share holders, minus the actor', () {
      expect(
        NotificationRecipients.expenseAdded(
          members,
          'b',
          shareUserIds: ['b', 'd'],
        ),
        ['d'],
      );
      expect(
        NotificationRecipients.expenseAdded(members, 'b', shareUserIds: ['b']),
        isEmpty,
      );
    });

    test('settlementRecorded: the other party', () {
      expect(
        NotificationRecipients.settlementRecorded(
          members,
          'b',
          fromUserId: 'b',
          toUserId: 'a',
        ),
        ['a'],
      );
      expect(
        NotificationRecipients.settlementRecorded(
          members,
          'a',
          fromUserId: 'b',
          toUserId: 'a',
        ),
        ['b'],
      );
    });

    test('photosAdded and eventFinished', () {
      expect(NotificationRecipients.photosAdded(members, 'c'), ['a', 'b', 'd']);
      expect(NotificationRecipients.eventFinished(members, 'a'), [
        'b',
        'c',
        'd',
      ]);
    });
  });

  group('text', () {
    String text(AppNotification n, {String recipient = 'a'}) => plainText(
      notificationText(
        n,
        eventTitle: 'Piknik',
        actorName: 'Mert',
        recipientId: recipient,
      ),
    );

    test('every type', () {
      expect(
        text(_n(NotificationType.memberJoined)),
        'Piknik · Mert etkinliğe katıldı.',
      );
      expect(
        text(
          _n(
            NotificationType.rsvpChanged,
            params: {NotificationParams.rsvp: 'yes'},
          ),
        ),
        'Piknik · Mert katılıyorum dedi.',
      );
      expect(
        text(
          _n(
            NotificationType.rsvpChanged,
            params: {NotificationParams.rsvp: 'maybe'},
          ),
        ),
        'Piknik · Mert belki dedi.',
      );
      expect(
        text(
          _n(
            NotificationType.rsvpChanged,
            params: {NotificationParams.rsvp: 'no'},
          ),
        ),
        'Piknik · Mert katılmıyorum dedi.',
      );
      expect(
        text(
          _n(
            NotificationType.timeChosen,
            params: {
              NotificationParams.time: DateTime(
                2026,
                9,
                19,
                11,
              ).toIso8601String(),
            },
          ),
        ),
        'Piknik · Mert zamanı seçti: 19 Eyl, Cmt • 11:00.',
      );
      expect(
        text(_n(NotificationType.timeCleared)),
        'Piknik · Mert seçilen zamanı geri aldı, oylama yeniden açık.',
      );
      expect(
        text(
          _n(
            NotificationType.taskClaimed,
            params: {NotificationParams.taskTitle: 'Mangal kömürü'},
          ),
        ),
        'Piknik · Mert "Mangal kömürü" görevini üstlendi.',
      );
      expect(
        text(
          _n(
            NotificationType.expenseAdded,
            params: {NotificationParams.amount: 12000},
          ),
        ),
        'Piknik · Mert ₺120,00 tutarında harcama ekledi.',
      );
      expect(
        text(_n(NotificationType.eventFinished)),
        'Piknik · Etkinlik tamamlandı. ${MemoryStoriesStrings.name} hazır!',
      );
      expect(
        text(
          _n(
            NotificationType.photosAdded,
            params: {NotificationParams.count: 3},
          ),
        ),
        'Piknik · Mert 3 fotoğraf ekledi.',
      );
    });

    test('settlement from the payer and from the receiver', () {
      final paid = _n(
        NotificationType.settlementRecorded,
        params: {
          NotificationParams.amount: 4833,
          NotificationParams.fromUserId: 'b',
          NotificationParams.toUserId: 'a',
        },
      );
      expect(text(paid), 'Piknik · Mert sana ₺48,33 ödedi.');
      final received = _n(
        NotificationType.settlementRecorded,
        params: {
          NotificationParams.amount: 4833,
          NotificationParams.fromUserId: 'a',
          NotificationParams.toUserId: 'b',
        },
      );
      expect(text(received), 'Piknik · Mert senden ₺48,33 aldığını kaydetti.');
    });

    test('event title and actor are bold', () {
      final segments = notificationText(
        _n(NotificationType.memberJoined),
        eventTitle: 'Piknik',
        actorName: 'Mert',
        recipientId: 'a',
      );
      expect(segments.where((s) => s.bold).map((s) => s.text), [
        'Piknik',
        'Mert',
      ]);
    });
  });

  group('day groups', () {
    final now = DateTime(2026, 11, 23, 0, 30);

    test('boundaries around midnight', () {
      NotificationDay day(DateTime t) => notificationDay(t, now);
      expect(day(DateTime(2026, 11, 23)), NotificationDay.today);
      expect(day(DateTime(2026, 11, 23, 2)), NotificationDay.today);
      expect(day(DateTime(2026, 11, 22, 23, 59)), NotificationDay.yesterday);
      expect(day(DateTime(2026, 11, 22)), NotificationDay.yesterday);
      expect(day(DateTime(2026, 11, 21, 23, 59)), NotificationDay.thisWeek);
      expect(day(DateTime(2026, 11, 16)), NotificationDay.thisWeek);
      expect(day(DateTime(2026, 11, 15, 23, 59)), NotificationDay.older);
    });

    test('groupByDay: day order, newest first, empty groups left out', () {
      final list = [
        _n(NotificationType.memberJoined, id: '1', at: DateTime(2026, 11, 10)),
        _n(
          NotificationType.memberJoined,
          id: '2',
          at: DateTime(2026, 11, 23, 0, 10),
        ),
        _n(
          NotificationType.memberJoined,
          id: '3',
          at: DateTime(2026, 11, 23, 0, 20),
        ),
        _n(NotificationType.memberJoined, id: '4', at: DateTime(2026, 11, 20)),
      ];
      final groups = groupByDay(list, now);
      expect(groups.map((g) => g.$1), [
        NotificationDay.today,
        NotificationDay.thisWeek,
        NotificationDay.older,
      ]);
      expect(groups.first.$2.map((n) => n.id), ['3', '2']);
    });

    test('photosAdded is in Anılar, the rest in Etkinlikler', () {
      for (final type in NotificationType.values) {
        expect(
          type.group,
          type == NotificationType.photosAdded
              ? NotificationGroup.memories
              : NotificationGroup.events,
        );
      }
    });
  });
}
