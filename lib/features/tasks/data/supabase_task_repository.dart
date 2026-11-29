import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/supabase_realtime.dart';
import '../../../core/turkish_text.dart';
import '../domain/task.dart';
import '../domain/task_failure.dart';
import '../domain/task_templates.dart';
import 'supabase_task_errors.dart';
import 'task_repository.dart';
import 'task_rows.dart';

/// [TaskRepository] on Supabase: RLS-checked selects for reading, the
/// functions of 0004_tasks.sql for every write. Templates are applied here
/// in Dart, one add_task call per new task.
class SupabaseTaskRepository implements TaskRepository {
  SupabaseTaskRepository(this._client);

  final SupabaseClient _client;

  /// Runs [action]; logs and maps any error. [operation] names it in the
  /// log, e.g. `tasks.claim`.
  Future<T> _guard<T>(String operation, Future<T> Function() action) async {
    try {
      return await action();
    } catch (error, stack) {
      AppLogger.error('TASKS', operation, error, stack);
      throw mapTaskError(error);
    }
  }

  void _validate(TaskDraft draft) {
    final errors = draft.validate();
    if (errors.isNotEmpty) throw InvalidTaskInput(errors);
  }

  Future<List<Task>> _tasks(String eventId) async {
    final rows = await _client
        .from('tasks')
        .select()
        .eq('event_id', eventId)
        .order('created_at')
        .order('id');
    return [for (final row in rows) TaskRows.task(row)];
  }

  @override
  Stream<List<Task>> watchTasks(String eventId) => realtimeQuery(
    client: _client,
    name: 'tasks-$eventId',
    fetch: () => _guard('tasks.watch', () => _tasks(eventId)),
    listen: (channel, refresh) => channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'tasks',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'event_id',
            value: eventId,
          ),
          callback: (_) => refresh(),
        )
        // Updates of the event row (e.g. the chosen time).
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'events',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: eventId,
          ),
          callback: (_) => refresh(),
        ),
  );

  Future<Task> _add(String eventId, TaskDraft draft) async {
    final row = await _client.rpc(
      'add_task',
      params: {'p_event_id': eventId, ...TaskRows.draftParams(draft)},
    );
    return TaskRows.task(row as Map<String, dynamic>);
  }

  @override
  Future<Task> addTask(
    String eventId,
    TaskDraft draft, {
    required String userId,
  }) => _guard('tasks.add', () async {
    _validate(draft);
    return _add(eventId, draft);
  });

  @override
  Future<List<Task>> addTasksFromTemplate(
    String eventId,
    EventTemplate template, {
    required String userId,
  }) => _guard('tasks.addFromTemplate', () async {
    final event = await _client
        .from('events')
        .select('owner_id')
        .eq('id', eventId)
        .maybeSingle();
    if (event == null) throw const TaskNotFound();
    if (event['owner_id'] != userId) throw const TaskEventOwnerOnly();
    final existing = {
      for (final task in await _tasks(eventId)) normalizeTitle(task.title),
    };
    final added = <Task>[];
    for (final item in template.tasks) {
      if (!existing.add(normalizeTitle(item.title))) continue;
      added.add(
        await _add(
          eventId,
          TaskDraft(title: item.title, category: item.category),
        ),
      );
    }
    return added;
  });

  @override
  Future<Task> updateTask(
    String taskId,
    TaskDraft draft, {
    required String userId,
  }) => _guard('tasks.update', () async {
    _validate(draft);
    final row = await _client.rpc(
      'update_task',
      params: {'p_task_id': taskId, ...TaskRows.draftParams(draft)},
    );
    return TaskRows.task(row as Map<String, dynamic>);
  });

  @override
  Future<void> deleteTask(String taskId, {required String userId}) =>
      _guard('tasks.delete', () async {
        await _client.rpc('delete_task', params: {'p_task_id': taskId});
      });

  @override
  Future<void> claimTask(String taskId, {required String userId}) =>
      _guard('tasks.claim', () async {
        await _client.rpc('claim_task', params: {'p_task_id': taskId});
      });

  @override
  Future<void> releaseTask(String taskId, {required String userId}) =>
      _guard('tasks.release', () async {
        await _client.rpc('release_task', params: {'p_task_id': taskId});
      });

  @override
  Future<void> setDone(String taskId, bool done, {required String userId}) =>
      _guard('tasks.setDone', () async {
        await _client.rpc(
          'set_task_done',
          params: {'p_task_id': taskId, 'p_done': done},
        );
      });
}
