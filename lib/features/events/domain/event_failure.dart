import '../../../core/domain_failure.dart';
import 'event_draft.dart';
import 'invite_code.dart';

sealed class EventFailure implements DomainFailure {
  const EventFailure();
}

final class EventNotFound extends EventFailure {
  const EventNotFound();
}

final class NotEventOwner extends EventFailure {
  const NotEventOwner();
}

final class NotEventMember extends EventFailure {
  const NotEventMember();
}

final class OwnerCannotLeave extends EventFailure {
  const OwnerCannotLeave();
}

final class LeaveWithOpenBalance extends EventFailure {
  const LeaveWithOpenBalance();
}

final class InvalidInviteCode extends EventFailure {
  const InvalidInviteCode(this.reason);

  final InviteCodeError reason;
}

final class InvalidEventInput extends EventFailure {
  const InvalidEventInput(this.errors);

  final List<EventFieldError> errors;
}

final class NetworkEventFailure extends EventFailure {
  const NetworkEventFailure();
}

final class UnknownEventFailure extends EventFailure {
  const UnknownEventFailure([this.cause]);

  final Object? cause;
}
