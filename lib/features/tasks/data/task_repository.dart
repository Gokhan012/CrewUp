import '../domain/task.dart';
import '../domain/task_templates.dart';

/// "Who brings what" tasks of an event. Every method throws a `TaskFailure`
/// on error. `userId` parameters are the acting, signed-in user (auth.uid()
/// in the backend).
abstract interface class TaskRepository {
  /// Tasks of the event, oldest first; updates live.
  Stream<List<Task>> watchTasks(String eventId);

  /// Members whose rsvp is not "no" (the event owner always); duplicates of
  /// existing titles are allowed.
  Future<Task> addTask(
    String eventId,
    TaskDraft draft, {
    required String userId,
  });

  /// Event owner only; skips tasks whose normalized title already exists.
  /// Returns the added tasks.
  Future<List<Task>> addTasksFromTemplate(
    String eventId,
    EventTemplate template, {
    required String userId,
  });

  /// The task's creator or the event owner.
  Future<Task> updateTask(
    String taskId,
    TaskDraft draft, {
    required String userId,
  });

  /// The task's creator or the event owner.
  Future<void> deleteTask(String taskId, {required String userId});

  /// Members whose rsvp is not "no"; the task must be unassigned.
  Future<void> claimTask(String taskId, {required String userId});

  /// The assignee only, and only while the task isn't done.
  Future<void> releaseTask(String taskId, {required String userId});

  /// The assignee or the event owner.
  Future<void> setDone(String taskId, bool done, {required String userId});
}
