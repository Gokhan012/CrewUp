import 'dart:async';

import '../../../core/watch_changes.dart';
import '../../../core/turkish_text.dart';
import '../../events/data/fake_event_repository.dart';
import '../../events/domain/event.dart';
import '../../events/domain/event_member.dart';
import '../../notifications/domain/app_notification.dart';
import '../../notifications/domain/notification_recipients.dart';
import '../domain/task.dart';
import '../domain/task_failure.dart';
import '../domain/task_templates.dart';
import 'fake_task_seed.dart';
import 'task_repository.dart';

/// In-memory [TaskRepository] that enforces the same rules as the backend.
/// Reads events, memberships and the clock from [events].
class FakeTaskRepository implements TaskRepository {
  FakeTaskRepository({
    required this.events,
    this.delay = const Duration(milliseconds: 300),
    bool seed = true,
  }) {
    if (seed) _tasks.addAll(fakeSeedTasks(events.findEvent));
    // Leaving frees the member's tasks, done state kept (leave_event in
    // 0004_tasks.sql).
    events.addLeaveListener((eventId, userId) {
      for (final task in [..._tasks]) {
        if (task.eventId == eventId && task.assigneeId == userId) {
          _tasks[_tasks.indexOf(task)] = task.copyWith(assigneeId: () => null);
        }
      }
      // A disposed repository may still be registered.
      if (!_changes.isClosed) _notify();
    });
  }

  final FakeEventRepository events;

  /// Artificial latency on every write, so loading states are visible.
  final Duration delay;

  final List<Task> _tasks = [];
  final _changes = StreamController<void>.broadcast();
  int _nextId = 1;

  @override
  Stream<List<Task>> watchTasks(String eventId) => _watch(
    () =>
        _tasks.where((t) => t.eventId == eventId).toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt)),
  );

  @override
  Future<Task> addTask(
    String eventId,
    TaskDraft draft, {
    required String userId,
  }) async {
    await Future<void>.delayed(delay);
    final member = _member(eventId, userId);
    if (member.rsvp == Rsvp.no && !member.isOwner) {
      throw const TaskDeclinedCantAdd();
    }
    _validate(draft);
    final task = _newTask(
      eventId,
      draft.title,
      draft.category,
      userId,
      note: draft.note,
    );
    _tasks.add(task);
    _notify();
    return task;
  }

  @override
  Future<List<Task>> addTasksFromTemplate(
    String eventId,
    EventTemplate template, {
    required String userId,
  }) async {
    await Future<void>.delayed(delay);
    final event = _event(eventId);
    if (!event.isOwnedBy(userId)) throw const TaskEventOwnerOnly();
    final existing = {
      for (final t in _tasks.where((t) => t.eventId == eventId))
        normalizeTitle(t.title),
    };
    final added = <Task>[];
    for (final item in template.tasks) {
      if (!existing.add(normalizeTitle(item.title))) continue;
      added.add(_newTask(eventId, item.title, item.category, userId));
    }
    _tasks.addAll(added);
    if (added.isNotEmpty) _notify();
    return added;
  }

  @override
  Future<Task> updateTask(
    String taskId,
    TaskDraft draft, {
    required String userId,
  }) async {
    await Future<void>.delayed(delay);
    final task = _editableTask(taskId, userId);
    _validate(draft);
    return _replace(
      task,
      task.copyWith(
        title: draft.title,
        category: draft.category,
        note: () => draft.note,
      ),
    );
  }

  @override
  Future<void> deleteTask(String taskId, {required String userId}) async {
    await Future<void>.delayed(delay);
    _tasks.remove(_editableTask(taskId, userId));
    _notify();
  }

  @override
  Future<void> claimTask(String taskId, {required String userId}) async {
    await Future<void>.delayed(delay);
    final task = _task(taskId);
    final member = _member(task.eventId, userId);
    if (member.rsvp == Rsvp.no) throw const TaskDeclinedMember();
    if (task.isClaimed) throw const TaskAlreadyClaimed();
    _replace(task, task.copyWith(assigneeId: () => userId));
    events.notify(
      NotificationType.taskClaimed,
      task.eventId,
      userId,
      NotificationRecipients.taskClaimed(
        events.membersOf(task.eventId),
        userId,
        taskCreatorId: task.createdBy,
      ),
      {NotificationParams.taskTitle: task.title},
    );
  }

  @override
  Future<void> releaseTask(String taskId, {required String userId}) async {
    await Future<void>.delayed(delay);
    final task = _task(taskId);
    if (task.assigneeId != userId) throw const TaskAssigneeOnly();
    if (task.done) throw const TaskDoneCantRelease();
    _replace(task, task.copyWith(assigneeId: () => null));
  }

  @override
  Future<void> setDone(
    String taskId,
    bool done, {
    required String userId,
  }) async {
    await Future<void>.delayed(delay);
    final task = _task(taskId);
    final event = _event(task.eventId);
    if (task.assigneeId != userId && !event.isOwnedBy(userId)) {
      throw const TaskAssigneeOrOwnerOnly();
    }
    _replace(
      task,
      task.copyWith(done: done, doneAt: () => done ? events.now() : null),
    );
  }

  void dispose() => _changes.close();

  // --- helpers ---

  /// Emits [read]'s current value on listen and after every change.
  Stream<T> _watch<T>(T Function() read) =>
      watchChanges([_changes.stream], read);

  void _notify() => _changes.add(null);

  Task _newTask(
    String eventId,
    String title,
    TaskCategory category,
    String userId, {
    String? note,
  }) => Task(
    id: 'new-task-${_nextId++}',
    eventId: eventId,
    title: title,
    category: category,
    note: note,
    createdBy: userId,
    createdAt: events.now(),
  );

  Task _replace(Task old, Task updated) {
    _tasks[_tasks.indexOf(old)] = updated;
    _notify();
    return updated;
  }

  Event _event(String eventId) =>
      events.findEvent(eventId) ?? (throw const TaskNotFound());

  EventMember _member(String eventId, String userId) {
    _event(eventId);
    return events.findMembership(eventId, userId) ??
        (throw const TaskMembersOnly());
  }

  Task _task(String taskId) {
    for (final task in _tasks) {
      if (task.id == taskId) return task;
    }
    throw const TaskNotFound();
  }

  /// Creator or event owner, and still a member.
  Task _editableTask(String taskId, String userId) {
    final task = _task(taskId);
    _member(task.eventId, userId);
    if (task.createdBy != userId && !_event(task.eventId).isOwnedBy(userId)) {
      throw const TaskCreatorOrOwnerOnly();
    }
    return task;
  }

  void _validate(TaskDraft draft) {
    final errors = draft.validate();
    if (errors.isNotEmpty) throw InvalidTaskInput(errors);
  }
}
