import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/task_failure.dart';

/// Maps backend errors to [TaskFailure]s. The SQL functions raise these
/// stable codes (keep in sync with the list in 0004_tasks.sql):
///   NOT_AUTHENTICATED, EVENT_NOT_FOUND, TASK_NOT_FOUND, NOT_MEMBER,
///   DECLINED_CANT_ADD, DECLINED_CANT_CLAIM, NOT_CREATOR_OR_OWNER,
///   TASK_ALREADY_CLAIMED, NOT_ASSIGNEE, TASK_DONE, NOT_ASSIGNEE_OR_OWNER,
///   INVALID_INPUT.
TaskFailure mapTaskError(Object error) {
  if (error is TaskFailure) return error;
  if (error is PostgrestException) {
    switch (error.message.trim()) {
      case 'EVENT_NOT_FOUND' || 'TASK_NOT_FOUND':
        return const TaskNotFound();
      case 'NOT_MEMBER':
        return const TaskMembersOnly();
      case 'DECLINED_CANT_ADD':
        return const TaskDeclinedCantAdd();
      case 'DECLINED_CANT_CLAIM':
        return const TaskDeclinedMember();
      case 'NOT_CREATOR_OR_OWNER':
        return const TaskCreatorOrOwnerOnly();
      case 'TASK_ALREADY_CLAIMED':
        return const TaskAlreadyClaimed();
      case 'NOT_ASSIGNEE':
        return const TaskAssigneeOnly();
      case 'TASK_DONE':
        return const TaskDoneCantRelease();
      case 'NOT_ASSIGNEE_OR_OWNER':
        return const TaskAssigneeOrOwnerOnly();
      case 'INVALID_INPUT':
        return const InvalidTaskInput([]);
      // A signed-out user never reaches the tasks screen.
      case 'NOT_AUTHENTICATED':
        return UnknownTaskFailure(error);
    }
    switch (error.code) {
      // check_violation, string too long, not null: the Dart validation
      // normally catches these first.
      case '23514' || '22001' || '23502':
        return const InvalidTaskInput([]);
      // .single() found no row (deleted or not visible under RLS).
      case 'PGRST116':
        return const TaskNotFound();
    }
  }
  if (error is SocketException ||
      error is TimeoutException ||
      error is AuthRetryableFetchException) {
    return const TaskNetworkFailure();
  }
  return UnknownTaskFailure(error);
}
