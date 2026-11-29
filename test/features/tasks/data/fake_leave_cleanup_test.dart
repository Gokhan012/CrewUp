import 'dart:math';

import 'package:etkinlik_organizatoru/features/auth/data/fake_user_store.dart';
import 'package:etkinlik_organizatoru/features/events/data/fake_event_repository.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_draft.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_member.dart';
import 'package:etkinlik_organizatoru/features/poll/data/fake_poll_repository.dart';
import 'package:etkinlik_organizatoru/features/tasks/data/fake_task_repository.dart';
import 'package:etkinlik_organizatoru/features/tasks/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';

const ece = 'user-1'; // owner
const mert = 'user-2'; // member who leaves
const selin = 'user-3'; // member who stays

final now = DateTime(2026, 11, 23, 10);

// Leaving an event frees the member's tasks and removes their votes, like
// leave_event in supabase/migrations/0004_tasks.sql.
void main() {
  late FakeEventRepository events;
  late FakePollRepository poll;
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
    poll = FakePollRepository(
      events: events,
      delay: Duration.zero,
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
    for (final user in [mert, selin]) {
      await events.joinByCode(event.inviteCode, userId: user);
      await events.setRsvp(event.id, Rsvp.yes, userId: user);
    }
  });

  tearDown(() {
    tasks.dispose();
    poll.dispose();
    events.dispose();
  });

  test('tasks become unassigned, done state kept; others untouched', () async {
    TaskDraft draft(String title) =>
        TaskDraft(title: title, category: TaskCategory.food);
    final open = await tasks.addTask(event.id, draft('Ekmek'), userId: ece);
    final done = await tasks.addTask(event.id, draft('Su'), userId: ece);
    final kept = await tasks.addTask(event.id, draft('Meyve'), userId: ece);
    await tasks.claimTask(open.id, userId: mert);
    await tasks.claimTask(done.id, userId: mert);
    await tasks.setDone(done.id, true, userId: mert);
    await tasks.claimTask(kept.id, userId: selin);

    await events.leaveEvent(event.id, userId: mert);

    final byId = {
      for (final t in await tasks.watchTasks(event.id).first) t.id: t,
    };
    expect(byId[open.id]!.assigneeId, isNull);
    expect(byId[open.id]!.done, isFalse);
    expect(byId[done.id]!.assigneeId, isNull);
    expect(byId[done.id]!.done, isTrue);
    expect(byId[done.id]!.doneAt, now);
    expect(byId[kept.id]!.assigneeId, selin);
  });

  test('the member\'s votes are removed, others stay', () async {
    final option = await poll.addOption(
      event.id,
      now.add(const Duration(days: 3)),
      userId: ece,
    );
    await poll.toggleVote(option.id, userId: mert);
    await poll.toggleVote(option.id, userId: selin);

    await events.leaveEvent(event.id, userId: mert);

    final votes = await poll.watchVotes(event.id).first;
    expect(votes.map((v) => v.userId), [selin]);
  });
}
