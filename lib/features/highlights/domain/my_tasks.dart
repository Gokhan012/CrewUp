import '../../events/domain/event.dart';
import '../../events/domain/event_member.dart';
import '../../tasks/domain/task.dart';

/// The tasks assigned to me in one event.
class EventTasks {
  const EventTasks(this.event, this.tasks);

  final Event event;

  /// Open ones first, each part oldest first; never empty.
  final List<Task> tasks;

  int get openCount => tasks.where((t) => !t.done).length;
}

/// Tasks assigned to [userId] across [events] ([tasksByEvent]: event id →
/// its tasks), grouped by event: events with open tasks first, then those
/// where all are done; each part in upcoming order. Events without such
/// tasks are left out.
List<EventTasks> myTasksByEvent({
  required List<MyEvent> events,
  required Map<String, List<Task>> tasksByEvent,
  required String userId,
}) {
  final sorted = [...events]
    ..sort((a, b) => compareByUpcoming(a.event, b.event));
  final groups = [
    for (final e in sorted)
      if ([
            for (final t in tasksByEvent[e.event.id] ?? const <Task>[])
              if (t.assigneeId == userId) t,
          ]
          case final mine when mine.isNotEmpty)
        EventTasks(e.event, _openFirst(mine)),
  ];
  return [
    ...groups.where((g) => g.openCount > 0),
    ...groups.where((g) => g.openCount == 0),
  ];
}

List<Task> _openFirst(List<Task> tasks) => [
  ...tasks.where((t) => !t.done),
  ...tasks.where((t) => t.done),
];
