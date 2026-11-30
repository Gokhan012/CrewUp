import '../../../core/domain_failure.dart';
import 'task.dart';

sealed class TaskFailure implements DomainFailure {
  const TaskFailure();
}

final class TaskNotFound extends TaskFailure {
  const TaskNotFound();
}

final class TaskMembersOnly extends TaskFailure {
  const TaskMembersOnly();
}

final class TaskCreatorOrOwnerOnly extends TaskFailure {
  const TaskCreatorOrOwnerOnly();
}

final class TaskEventOwnerOnly extends TaskFailure {
  const TaskEventOwnerOnly();
}

final class TaskDeclinedMember extends TaskFailure {
  const TaskDeclinedMember();
}

final class TaskDeclinedCantAdd extends TaskFailure {
  const TaskDeclinedCantAdd();
}

final class TaskAlreadyClaimed extends TaskFailure {
  const TaskAlreadyClaimed();
}

final class TaskAssigneeOnly extends TaskFailure {
  const TaskAssigneeOnly();
}

final class TaskAssigneeOrOwnerOnly extends TaskFailure {
  const TaskAssigneeOrOwnerOnly();
}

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

  final Object? cause;
}
