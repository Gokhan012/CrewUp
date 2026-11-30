import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/poll.dart';
import '../domain/poll_failure.dart';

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
      case 'NOT_AUTHENTICATED':
        return UnknownPollFailure(error);
    }
    if (error.code == 'PGRST116') return const PollItemNotFound();
  }
  if (error is SocketException ||
      error is TimeoutException ||
      error is AuthRetryableFetchException) {
    return const PollNetworkFailure();
  }
  return UnknownPollFailure(error);
}
