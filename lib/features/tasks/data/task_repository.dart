import '../domain/task.dart';
import '../domain/task_templates.dart';

abstract interface class TaskRepository {
  Stream<List<Task>> watchTasks(String eventId);

  Future<Task> addTask(
    String eventId,
    TaskDraft draft, {
    required String userId,
  });

  Future<List<Task>> addTasksFromTemplate(
    String eventId,
    EventTemplate template, {
    required String userId,
  });

  Future<Task> updateTask(
    String taskId,
    TaskDraft draft, {
    required String userId,
  });

  Future<void> deleteTask(String taskId, {required String userId});

  Future<void> claimTask(String taskId, {required String userId});

  Future<void> releaseTask(String taskId, {required String userId});

  Future<void> setDone(String taskId, bool done, {required String userId});
}
