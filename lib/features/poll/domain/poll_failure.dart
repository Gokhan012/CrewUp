import '../../../core/domain_failure.dart';
import 'poll.dart';

/// Errors a `PollRepository` can throw. The Supabase implementation maps its
/// errors to the same set.
sealed class PollFailure implements DomainFailure {
  const PollFailure();
}

/// The event or option doesn't exist (or isn't visible).
final class PollItemNotFound extends PollFailure {
  const PollItemNotFound();
}

/// Only the owner adds/deletes options and chooses or clears the time.
final class PollOwnerOnly extends PollFailure {
  const PollOwnerOnly();
}

/// Only members of the event vote.
final class PollMembersOnly extends PollFailure {
  const PollMembersOnly();
}

/// A time is chosen; the owner must clear it before the poll changes.
final class PollClosed extends PollFailure {
  const PollClosed();
}

final class InvalidTimeOption extends PollFailure {
  const InvalidTimeOption(this.reason);

  final TimeOptionError reason;
}

final class PollNetworkFailure extends PollFailure {
  const PollNetworkFailure();
}

final class UnknownPollFailure extends PollFailure {
  const UnknownPollFailure([this.cause]);

  /// Original error, for debugging only; never shown to the user.
  final Object? cause;
}
