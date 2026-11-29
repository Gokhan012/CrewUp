import '../domain/task.dart';

/// Pure row <-> model mapping for `tasks`. Timestamps arrive in UTC and
/// become local.
abstract final class TaskRows {
  static DateTime? _time(Object? value) =>
      value == null ? null : DateTime.parse(value as String).toLocal();

  static TaskCategory category(Object? value) => TaskCategory.values.firstWhere(
    (c) => c.name == value,
    orElse: () => TaskCategory.other,
  );

  static Task task(Map<String, dynamic> row) => Task(
    id: row['id'] as String,
    eventId: row['event_id'] as String,
    title: row['title'] as String,
    category: category(row['category']),
    note: row['note'] as String?,
    createdBy: row['created_by'] as String,
    assigneeId: row['assignee_id'] as String?,
    done: row['done'] as bool? ?? false,
    doneAt: _time(row['done_at']),
    createdAt: _time(row['created_at'])!,
  );

  /// Parameters of add_task (with p_event_id) and update_task (with
  /// p_task_id).
  static Map<String, dynamic> draftParams(TaskDraft draft) => {
    'p_title': draft.title,
    'p_category': draft.category.name,
    'p_note': draft.note,
  };
}
