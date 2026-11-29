import 'dart:math';

import 'package:etkinlik_organizatoru/core/turkish_text.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_user_store.dart';
import 'package:etkinlik_organizatoru/features/events/data/fake_event_repository.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_draft.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_member.dart';
import 'package:etkinlik_organizatoru/features/tasks/data/fake_task_repository.dart';
import 'package:etkinlik_organizatoru/features/tasks/domain/task.dart';
import 'package:etkinlik_organizatoru/features/tasks/domain/task_failure.dart';
import 'package:etkinlik_organizatoru/features/tasks/domain/task_templates.dart';
import 'package:etkinlik_organizatoru/features/tasks/domain/task_warnings.dart';
import 'package:flutter_test/flutter_test.dart';

const ece = 'user-1'; // owner
const mert = 'user-2'; // member, yes
const selin = 'user-3'; // member, no
const berk = 'user-4'; // not a member

final now = DateTime(2026, 11, 23, 10);

void main() {
  late FakeEventRepository events;
  late FakeTaskRepository tasks;
  late Event event;

  setUp(() async {
    events = FakeEventRepository(
      users: FakeUserStore(),
      delay: Duration.zero,
      random: Random(1),
      clock: () => now,
      seed: false,
    );
    tasks = FakeTaskRepository(
      events: events,
      delay: Duration.zero,
      seed: false,
    );
    event = await events.createEvent(
      EventDraft(title: 'Piknik', category: EventCategory.picnic),
      userId: ece,
    );
    await events.joinByCode(event.inviteCode, userId: mert);
    await events.setRsvp(event.id, Rsvp.yes, userId: mert);
    await events.joinByCode(event.inviteCode, userId: selin);
    await events.setRsvp(event.id, Rsvp.no, userId: selin);
  });

  tearDown(() {
    tasks.dispose();
    events.dispose();
  });

  TaskDraft draft(String title) =>
      TaskDraft(title: title, category: TaskCategory.food);
  Future<Task> current(String id) async =>
      (await tasks.watchTasks(event.id).first).singleWhere((t) => t.id == id);

  group('add', () {
    test('members add; non-members can\'t', () async {
      final a = await tasks.addTask(event.id, draft('Köfte'), userId: mert);
      expect(a.createdBy, mert);
      expect(a.assigneeId, isNull);
      expect(a.done, isFalse);
      expect(a.createdAt, now);
      await expectLater(
        tasks.addTask(event.id, draft('Su'), userId: berk),
        throwsA(isA<TaskMembersOnly>()),
      );
      expect(await tasks.watchTasks(event.id).first, hasLength(1));
    });

    test('rsvp "no" can\'t add; the owner can even with "no"', () async {
      await expectLater(
        tasks.addTask(event.id, draft('Ekmek'), userId: selin),
        throwsA(isA<TaskDeclinedCantAdd>()),
      );
      await events.setRsvp(event.id, Rsvp.no, userId: ece);
      await tasks.addTask(event.id, draft('Ekmek'), userId: ece);
      expect(await tasks.watchTasks(event.id).first, hasLength(1));
    });

    test('duplicate titles are allowed', () async {
      await tasks.addTask(event.id, draft('Su'), userId: ece);
      await tasks.addTask(event.id, draft('su!'), userId: mert);
      expect(await tasks.watchTasks(event.id).first, hasLength(2));
    });

    test('invalid input fails', () async {
      await expectLater(
        tasks.addTask(event.id, draft('a'), userId: ece),
        throwsA(isA<InvalidTaskInput>()),
      );
    });
  });

  group('edit and delete', () {
    late Task mine;
    setUp(
      () async =>
          mine = await tasks.addTask(event.id, draft('Köfte'), userId: mert),
    );

    test('creator edits', () async {
      final updated = await tasks.updateTask(
        mine.id,
        TaskDraft(title: 'Kuzu şiş', category: TaskCategory.food, note: '1 kg'),
        userId: mert,
      );
      expect(updated.title, 'Kuzu şiş');
      expect(updated.note, '1 kg');
    });

    test('event owner edits and deletes others\' tasks', () async {
      await tasks.updateTask(mine.id, draft('Kuzu'), userId: ece);
      await tasks.deleteTask(mine.id, userId: ece);
      expect(await tasks.watchTasks(event.id).first, isEmpty);
    });

    test('other members can\'t edit or delete', () async {
      await expectLater(
        tasks.updateTask(mine.id, draft('Benim'), userId: selin),
        throwsA(isA<TaskCreatorOrOwnerOnly>()),
      );
      await expectLater(
        tasks.deleteTask(mine.id, userId: selin),
        throwsA(isA<TaskCreatorOrOwnerOnly>()),
      );
    });
  });

  group('claim, release, done', () {
    late Task task;
    setUp(
      () async =>
          task = await tasks.addTask(event.id, draft('Köfte'), userId: ece),
    );

    test('member claims an unassigned task', () async {
      await tasks.claimTask(task.id, userId: mert);
      expect((await current(task.id)).assigneeId, mert);
    });

    test('already claimed tasks can\'t be claimed again', () async {
      await tasks.claimTask(task.id, userId: mert);
      await expectLater(
        tasks.claimTask(task.id, userId: ece),
        throwsA(isA<TaskAlreadyClaimed>()),
      );
    });

    test('rsvp "no" and non-members can\'t claim', () async {
      await expectLater(
        tasks.claimTask(task.id, userId: selin),
        throwsA(isA<TaskDeclinedMember>()),
      );
      await expectLater(
        tasks.claimTask(task.id, userId: berk),
        throwsA(isA<TaskMembersOnly>()),
      );
    });

    test('pending and maybe members can claim', () async {
      await events.setRsvp(event.id, Rsvp.maybe, userId: mert);
      await tasks.claimTask(task.id, userId: mert);
      expect((await current(task.id)).assigneeId, mert);
    });

    test('only the assignee releases', () async {
      await tasks.claimTask(task.id, userId: mert);
      await expectLater(
        tasks.releaseTask(task.id, userId: ece),
        throwsA(isA<TaskAssigneeOnly>()),
      );
      await tasks.releaseTask(task.id, userId: mert);
      expect((await current(task.id)).assigneeId, isNull);
    });

    test('assignee or owner marks done; others can\'t', () async {
      await tasks.claimTask(task.id, userId: mert);
      await tasks.setDone(task.id, true, userId: mert);
      var t = await current(task.id);
      expect(t.done, isTrue);
      expect(t.doneAt, now);

      await tasks.setDone(task.id, false, userId: ece);
      t = await current(task.id);
      expect(t.done, isFalse);
      expect(t.doneAt, isNull);

      await expectLater(
        tasks.setDone(task.id, true, userId: selin),
        throwsA(isA<TaskAssigneeOrOwnerOnly>()),
      );
    });

    test('a done task can\'t be released until marked undone', () async {
      await tasks.claimTask(task.id, userId: mert);
      await tasks.setDone(task.id, true, userId: mert);
      await expectLater(
        tasks.releaseTask(task.id, userId: mert),
        throwsA(isA<TaskDoneCantRelease>()),
      );
      await tasks.setDone(task.id, false, userId: mert);
      await tasks.releaseTask(task.id, userId: mert);
      expect((await current(task.id)).assigneeId, isNull);
    });
  });

  group('template', () {
    final template = templateFor(EventCategory.picnic)!;

    test('owner adds all template tasks, unassigned', () async {
      final added = await tasks.addTasksFromTemplate(
        event.id,
        template,
        userId: ece,
      );
      expect(added, hasLength(template.tasks.length));
      expect(
        added.every((t) => t.assigneeId == null && t.createdBy == ece),
        isTrue,
      );
    });

    test('skips titles that already exist (normalized)', () async {
      await tasks.addTask(event.id, draft('EKMEK!'), userId: mert);
      await tasks.addTask(event.id, draft('ayran  ve SU'), userId: mert);

      final added = await tasks.addTasksFromTemplate(
        event.id,
        template,
        userId: ece,
      );
      expect(added, hasLength(template.tasks.length - 2));
      final all = await tasks.watchTasks(event.id).first;
      for (final title in ['ekmek', 'ayran ve su']) {
        expect(
          all.where((t) => normalizeTitle(t.title) == title),
          hasLength(1),
        );
      }

      // Applying it again adds nothing.
      expect(
        await tasks.addTasksFromTemplate(event.id, template, userId: ece),
        isEmpty,
      );
    });

    test('owner only', () async {
      await expectLater(
        tasks.addTasksFromTemplate(event.id, template, userId: mert),
        throwsA(isA<TaskEventOwnerOnly>()),
      );
    });
  });

  group('seed', () {
    late FakeEventRepository seededEvents;
    late FakeTaskRepository seeded;
    setUp(() {
      seededEvents = FakeEventRepository(
        users: FakeUserStore(),
        delay: Duration.zero,
        clock: () => now,
      );
      seeded = FakeTaskRepository(events: seededEvents, delay: Duration.zero);
    });

    test('picnic shows both warnings', () async {
      final warnings = taskWarnings(await seeded.watchTasks('event-1').first);
      expect(warnings, [
        const UnclaimedCategory(TaskCategory.food),
        const DuplicateItem('Mangal kömürü', ['user-1', 'user-2']),
      ]);
    });

    test('Film Gecesi is empty, Ev Partisi is fully done', () async {
      expect(await seeded.watchTasks('event-4').first, isEmpty);
      final party = await seeded.watchTasks('event-5').first;
      expect(party, isNotEmpty);
      expect(party.every((t) => t.done && t.isClaimed), isTrue);
    });

    test(
      'creators and assignees are members; "no" members claim nothing',
      () async {
        for (final id in ['event-1', 'event-2', 'event-3', 'event-5']) {
          for (final task in await seeded.watchTasks(id).first) {
            expect(seededEvents.findMembership(id, task.createdBy), isNotNull);
            final assignee = task.assigneeId;
            if (assignee != null) {
              final m = seededEvents.findMembership(id, assignee);
              expect(m, isNotNull, reason: task.title);
              expect(m!.rsvp, isNot(Rsvp.no), reason: task.title);
            }
          }
        }
      },
    );
  });
}
