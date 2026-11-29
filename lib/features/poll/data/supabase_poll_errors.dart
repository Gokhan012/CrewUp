import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/poll.dart';
import '../domain/poll_failure.dart';

/// Maps backend errors to [PollFailure]s. The SQL functions raise these
/// stable codes (keep in sync with the list in 0003_poll.sql):
///   NOT_AUTHENTICATED, EVENT_NOT_FOUND, OPTION_NOT_FOUND, NOT_OWNER,
///   NOT_MEMBER, POLL_CLOSED, INVALID_TIME, DUPLICATE_OPTION,
///   TOO_MANY_OPTIONS.
PollFailure mapPollError(Object error) {
  if (error is PollFailure) return error;
  if (error is PostgrestException) {
    switch (error.message.trim()) {
      case 'EVENT_NOT_FOUND' || 'OPTION_NOT_FOUND':
        return const PollItemNotFound();
      case 'NOT_OWNER':
        return const PollOwnerOnly();
      case 'NOT_MEMBER':
        return const PollMembersOnly();
      case 'POLL_CLOSED':
        return const PollClosed();
      case 'INVALID_TIME':
        return const InvalidTimeOption(TimeOptionError.inPast);
      case 'DUPLICATE_OPTION':
        return const InvalidTimeOption(TimeOptionError.duplicate);
      case 'TOO_MANY_OPTIONS':
        return const InvalidTimeOption(TimeOptionError.tooMany);
      // A signed-out user never reaches the poll screen.
      case 'NOT_AUTHENTICATED':
        return UnknownPollFailure(error);
    }
    // .single() found no row (deleted or not visible under RLS).
    if (error.code == 'PGRST116') return const PollItemNotFound();
  }
  if (error is SocketException ||
      error is TimeoutException ||
      error is AuthRetryableFetchException) {
    return const PollNetworkFailure();
  }
  return UnknownPollFailure(error);
}
