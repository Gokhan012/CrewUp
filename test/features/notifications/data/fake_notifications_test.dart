import 'dart:math';

import 'package:etkinlik_organizatoru/core/money.dart';
import 'package:etkinlik_organizatoru/features/album/data/fake_photo_repository.dart';
import 'package:etkinlik_organizatoru/features/album/domain/photo.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_user_store.dart';
import 'package:etkinlik_organizatoru/features/events/data/fake_event_repository.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_draft.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_member.dart';
import 'package:etkinlik_organizatoru/features/expenses/data/fake_expense_repository.dart';
import 'package:etkinlik_organizatoru/features/expenses/domain/expense.dart';
import 'package:etkinlik_organizatoru/features/expenses/domain/expense_draft.dart';
import 'package:etkinlik_organizatoru/features/notifications/data/fake_notification_repository.dart';
import 'package:etkinlik_organizatoru/features/notifications/data/fake_notification_store.dart';
import 'package:etkinlik_organizatoru/features/notifications/domain/app_notification.dart';
import 'package:etkinlik_organizatoru/features/notifications/domain/notification_failure.dart';
import 'package:etkinlik_organizatoru/features/poll/data/fake_poll_repository.dart';
import 'package:etkinlik_organizatoru/features/tasks/data/fake_task_repository.dart';
import 'package:etkinlik_organizatoru/features/tasks/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';

const ece = 'user-1'; // owner
const mert = 'user-2';
const selin = 'user-3';
const berk = 'user-4';

final now = DateTime(2026, 11, 23, 10);

void main() {
  late FakeNotificationStore store;
  late FakeNotificationRepository repo;
  late FakeEventRepository events;
  late Event event;

  setUp(() async {
    store = FakeNotificationStore();
    repo = FakeNotificationRepository(
      store: store,
      clock: () => now,
      delay: Duration.zero,
    );
    events = FakeEventRepository(
      users: FakeUserStore(),
      delay: Duration.zero,
      random: Random(1),
      clock: () => now,
      seed: false,
      notifications: store,
    );
    event = await events.createEvent(
      EventDraft(title: 'Kamp', category: EventCategory.camp),
      userId: ece,
    );
  });

  Future<List<AppNotification>> mine(String userId) =>
      repo.watchMyNotifications(userId).first;
  List<(String, NotificationType)> all() => [
    for (final n in store.rows) (n.recipientId, n.type),
  ];

  test('join and rsvp notify the owner only', () async {
    await events.joinByCode(event.inviteCode, userId: mert);
    await events.setRsvp(event.id, Rsvp.yes, userId: mert);
    await events.setRsvp(event.id, Rsvp.yes, userId: mert); // unchanged
    await events.setRsvp(event.id, Rsvp.maybe, userId: ece); // owner
    expect(all(), [
      (ece, NotificationType.memberJoined),
      (ece, NotificationType.rsvpChanged),
    ]);
    expect(store.rows.last.text(NotificationParams.rsvp), 'yes');
    expect(store.rows.last.actorId, mert);
    expect(store.rows.last.createdAt, now);
  });

  group('with members', () {
    setUp(() async {
      for (final u in [mert, selin]) {
        await events.joinByCode(event.inviteCode, userId: u);
        await events.setRsvp(event.id, Rsvp.yes, userId: u);
      }
      store.rows.clear();
    });

    test('poll, finish: everyone but the owner', () async {
      final poll = FakePollRepository(
        events: events,
        delay: Duration.zero,
        seed: false,
      );
      final option = await poll.addOption(
        event.id,
        DateTime(2026, 12, 5, 10),
        userId: ece,
      );
      await poll.chooseOption(event.id, option.id, userId: ece);
      await poll.clearChoice(event.id, userId: ece);
      await poll.clearChoice(event.id, userId: ece); // nothing chosen
      await events.setFinished(event.id, finished: true, userId: ece);
      await events.setFinished(event.id, finished: false, userId: ece);
      expect(all(), [
        (mert, NotificationType.timeChosen),
        (selin, NotificationType.timeChosen),
        (mert, NotificationType.timeCleared),
        (selin, NotificationType.timeCleared),
        (mert, NotificationType.eventFinished),
        (selin, NotificationType.eventFinished),
      ]);
    });

    test('task, expense, settlement, photos', () async {
      final tasks = FakeTaskRepository(
        events: events,
        delay: Duration.zero,
        seed: false,
      );
      final task = await tasks.addTask(
        event.id,
        TaskDraft(title: 'Su', category: TaskCategory.drinks),
        userId: mert,
      );
      await tasks.claimTask(task.id, userId: selin);
      expect(all(), [
        (ece, NotificationType.taskClaimed),
        (mert, NotificationType.taskClaimed),
      ]);
      store.rows.clear();

      final expenses = FakeExpenseRepository(
        events: events,
        delay: Duration.zero,
        seed: false,
      );
      await expenses.addExpense(
        event.id,
        ExpenseDraft(
          title: 'Benzin',
          amount: const Money.lira(90),
          payerId: mert,
          splitType: SplitType.equal,
          participantIds: [mert, selin],
        ),
        userId: mert,
      );
      await expenses.addSettlement(
        event.id,
        fromUserId: selin,
        toUserId: mert,
        amount: const Money.lira(45),
        userId: selin,
      );
      expect(all(), [
        (selin, NotificationType.expenseAdded),
        (mert, NotificationType.settlementRecorded),
      ]);
      expect(store.rows.first.number(NotificationParams.amount), 9000);
      store.rows.clear();

      final photos = FakePhotoRepository(
        events: events,
        delay: Duration.zero,
        seed: false,
      );
      await photos.addPhotos(event.id, [
        for (var i = 0; i < 3; i++)
          PickedPhoto(path: '/p$i.jpg', width: 1, height: 1),
      ], userId: selin);
      expect(all(), [
        (ece, NotificationType.photosAdded),
        (mert, NotificationType.photosAdded),
      ]);
      expect(store.rows.first.number(NotificationParams.count), 3);
      expect(
        store.rows.first.text(NotificationParams.photoIds)!.split(','),
        hasLength(3),
      );
    });

    test('failed mutations write nothing', () async {
      final tasks = FakeTaskRepository(
        events: events,
        delay: Duration.zero,
        seed: false,
      );
      final task = await tasks.addTask(
        event.id,
        TaskDraft(title: 'Su', category: TaskCategory.drinks),
        userId: mert,
      );
      await tasks.claimTask(task.id, userId: selin);
      store.rows.clear();
      await expectLater(
        tasks.claimTask(task.id, userId: mert),
        throwsA(anything),
      );
      await expectLater(
        events.setFinished(event.id, finished: true, userId: mert),
        throwsA(anything),
      );
      await expectLater(
        events.joinByCode('ZZZZZZ', userId: berk),
        throwsA(anything),
      );
      expect(store.rows, isEmpty);
    });

    test(
      'leaving removes my notifications of that event; delete all',
      () async {
        await events.setFinished(event.id, finished: true, userId: ece);
        await events.joinByCode(event.inviteCode, userId: berk);
        expect(await mine(mert), hasLength(1));

        await events.leaveEvent(event.id, userId: mert);
        expect(await mine(mert), isEmpty);
        expect(await mine(selin), hasLength(1));
        expect(await mine(ece), hasLength(1)); // berk joined

        await events.deleteEvent(event.id, userId: ece);
        expect(store.rows, isEmpty);
      },
    );
  });

  group('repository', () {
    setUp(() async {
      await events.joinByCode(event.inviteCode, userId: mert);
      await events.joinByCode(event.inviteCode, userId: selin);
    });

    test('unread count, markRead, markAllRead', () async {
      expect(await repo.watchUnreadCount(ece).first, 2);
      final first = (await mine(ece)).first;
      await repo.markRead(first.id, userId: ece);
      expect(await repo.watchUnreadCount(ece).first, 1);
      expect((await mine(ece)).firstWhere((n) => n.id == first.id).readAt, now);
      await repo.markAllRead(userId: ece);
      expect(await repo.watchUnreadCount(ece).first, 0);
    });

    test('only the recipient marks or deletes', () async {
      final n = (await mine(ece)).first;
      await expectLater(
        repo.markRead(n.id, userId: mert),
        throwsA(isA<NotificationRecipientOnly>()),
      );
      await expectLater(
        repo.delete(n.id, userId: mert),
        throwsA(isA<NotificationRecipientOnly>()),
      );
      await repo.markAllRead(userId: mert);
      expect(await repo.watchUnreadCount(ece).first, 2);

      await repo.delete(n.id, userId: ece);
      expect(await mine(ece), hasLength(1));
      await expectLater(
        repo.delete(n.id, userId: ece),
        throwsA(isA<NotificationNotFound>()),
      );
    });
  });

  test('seed: 5-6 per user, mixed read state, all four day groups', () {
    final seeded = FakeNotificationStore(seedAt: now);
    for (final user in [ece, mert, selin, berk]) {
      final rows = seeded.rows.where((n) => n.recipientId == user).toList();
      expect(rows.length, inInclusiveRange(4, 6), reason: user);
      expect(rows.any((n) => n.isRead), isTrue);
      expect(rows.any((n) => !n.isRead), isTrue);
      expect(rows.every((n) => n.actorId != user), isTrue);
    }
    final days = {
      for (final n in seeded.rows) notificationDay(n.createdAt, now),
    };
    expect(days, NotificationDay.values.toSet());
  });
}
