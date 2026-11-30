import '../../../core/domain_failure.dart';
import 'poll.dart';

sealed class PollFailure implements DomainFailure {
  const PollFailure();
}

final class PollItemNotFound extends PollFailure {
  const PollItemNotFound();
}

final class PollOwnerOnly extends PollFailure {
  const PollOwnerOnly();
}

final class PollMembersOnly extends PollFailure {
  const PollMembersOnly();
}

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

  final Object? cause;
}
