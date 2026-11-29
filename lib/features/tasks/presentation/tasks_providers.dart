import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/app_config.dart';

import '../../events/presentation/events_providers.dart';
import '../data/fake_task_repository.dart';
import '../data/supabase_task_repository.dart';
import '../data/task_repository.dart';
import '../domain/task.dart';

/// The tasks backend: Supabase in Supabase mode, the fake otherwise.
final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  if (ref.watch(appConfigProvider).isSupabase) {
    return SupabaseTaskRepository(Supabase.instance.client);
  }
  final repository = FakeTaskRepository(
    events: ref.watch(fakeEventRepositoryProvider),
  );
  ref.onDispose(repository.dispose);
  return repository;
});

final tasksProvider = StreamProvider.autoDispose.family<List<Task>, String>(
  (ref, eventId) => ref.watch(taskRepositoryProvider).watchTasks(eventId),
);
