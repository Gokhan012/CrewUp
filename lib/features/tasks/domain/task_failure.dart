import '../../../core/domain_failure.dart';
import 'task.dart';

/// Errors a `TaskRepository` can throw. The Supabase implementation maps its
/// errors to the same set.
sealed class TaskFailure implements DomainFailure {
  const TaskFailure();
}

/// The event or task doesn't exist (or isn't visible).
final class TaskNotFound extends TaskFailure {
  const TaskNotFound();
}

final class TaskMembersOnly extends TaskFailure {
  const TaskMembersOnly();
}

/// Edit and delete: the task's creator or the event owner.
final class TaskCreatorOrOwnerOnly extends TaskFailure {
  const TaskCreatorOrOwnerOnly();
}

/// Adding the template tasks: the event owner.
final class TaskEventOwnerOnly extends TaskFailure {
  const TaskEventOwnerOnly();
}

/// A member who answered "no" can't claim tasks.
final class TaskDeclinedMember extends TaskFailure {
  const TaskDeclinedMember();
}

/// A member who answered "no" can't add tasks (the event owner can).
final class TaskDeclinedCantAdd extends TaskFailure {
  const TaskDeclinedCantAdd();
}

final class TaskAlreadyClaimed extends TaskFailure {
  const TaskAlreadyClaimed();
}

/// Release: only the assignee.
final class TaskAssigneeOnly extends TaskFailure {
  const TaskAssigneeOnly();
}

/// Done / undone: the assignee or the event owner.
final class TaskAssigneeOrOwnerOnly extends TaskFailure {
  const TaskAssigneeOrOwnerOnly();
}

/// A done task must be marked undone before it is released.
final class TaskDoneCantRelease extends TaskFailure {
  const TaskDoneCantRelease();
}

final class InvalidTaskInput extends TaskFailure {
  const InvalidTaskInput(this.errors);

  final List<TaskFieldError> errors;
}

final class TaskNetworkFailure extends TaskFailure {
  const TaskNetworkFailure();
}

final class UnknownTaskFailure extends TaskFailure {
  const UnknownTaskFailure([this.cause]);

  /// Original error, for debugging only; never shown to the user.
  final Object? cause;
}
