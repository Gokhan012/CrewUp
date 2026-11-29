/// Kind of item. Stored as its [name] in the future `tasks.category` column.
enum TaskCategory { food, drinks, equipment, transport, other }

/// "Who brings what" item. Maps 1:1 to a row of the future `tasks` table
/// (id, event_id, title, category, note, created_by, assignee_id, done,
/// done_at, created_at).
class Task {
  const Task({
    required this.id,
    required this.eventId,
    required this.title,
    required this.category,
    this.note,
    required this.createdBy,
    this.assigneeId,
    this.done = false,
    this.doneAt,
    required this.createdAt,
  });

  final String id;
  final String eventId;
  final String title;
  final TaskCategory category;
  final String? note;
  final String createdBy;

  /// Who brings it; null while nobody has claimed it.
  final String? assigneeId;
  final bool done;
  final DateTime? doneAt;
  final DateTime createdAt;

  bool get isClaimed => assigneeId != null;

  Task copyWith({
    String? title,
    TaskCategory? category,
    String? Function()? note,
    String? Function()? assigneeId,
    bool? done,
    DateTime? Function()? doneAt,
  }) => Task(
    id: id,
    eventId: eventId,
    title: title ?? this.title,
    category: category ?? this.category,
    note: note != null ? note() : this.note,
    createdBy: createdBy,
    assigneeId: assigneeId != null ? assigneeId() : this.assigneeId,
    done: done ?? this.done,
    doneAt: doneAt != null ? doneAt() : this.doneAt,
    createdAt: createdAt,
  );

  @override
  bool operator ==(Object other) =>
      other is Task &&
      other.id == id &&
      other.eventId == eventId &&
      other.title == title &&
      other.category == category &&
      other.note == note &&
      other.createdBy == createdBy &&
      other.assigneeId == assigneeId &&
      other.done == done &&
      other.doneAt == doneAt &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(
    id,
    eventId,
    title,
    category,
    note,
    createdBy,
    assigneeId,
    done,
    doneAt,
    createdAt,
  );

  @override
  String toString() => 'Task($id, $title, $assigneeId, done: $done)';
}

enum TaskFieldError { titleRequired, titleTooShort, titleTooLong, noteTooLong }

/// User input for adding or editing a task.
class TaskDraft {
  TaskDraft({required String title, required this.category, String? note})
    : title = title.trim(),
      note = (note?.trim().isEmpty ?? true) ? null : note!.trim();

  static const titleMin = 2;
  static const titleMax = 60;
  static const noteMax = 200;

  final String title;
  final TaskCategory category;
  final String? note;

  List<TaskFieldError> validate() => [
    ?validateTitle(title),
    ?validateNote(note),
  ];

  // Lengths are counted in code points, like Postgres char_length().
  static TaskFieldError? validateTitle(String? value) {
    final length = (value ?? '').trim().runes.length;
    if (length == 0) return TaskFieldError.titleRequired;
    if (length < titleMin) return TaskFieldError.titleTooShort;
    if (length > titleMax) return TaskFieldError.titleTooLong;
    return null;
  }

  static TaskFieldError? validateNote(String? value) =>
      (value ?? '').trim().runes.length > noteMax
      ? TaskFieldError.noteTooLong
      : null;
}
