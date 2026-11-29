import '../../../core/domain_failure.dart';
import 'event_draft.dart';
import 'invite_code.dart';

/// Errors an `EventRepository` can throw. The Supabase implementation maps
/// its errors to the same set.
sealed class EventFailure implements DomainFailure {
  const EventFailure();
}

/// No event with this id or invite code (or not visible to the user).
final class EventNotFound extends EventFailure {
  const EventNotFound();
}

/// Only the owner may do this (edit, delete).
final class NotEventOwner extends EventFailure {
  const NotEventOwner();
}

/// The user is not a member of the event.
final class NotEventMember extends EventFailure {
  const NotEventMember();
}

/// The owner can't leave their own event, only delete it.
final class OwnerCannotLeave extends EventFailure {
  const OwnerCannotLeave();
}

/// A member can't leave while their expense balance isn't zero.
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

  /// Original error, for debugging only; never shown to the user.
  final Object? cause;
}
