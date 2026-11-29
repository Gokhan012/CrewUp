import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/event_failure.dart';
import '../domain/invite_code.dart';

/// Maps backend errors to [EventFailure]s. The SQL functions raise these
/// stable codes (keep in sync with the list in 0002_events.sql):
///   NOT_AUTHENTICATED, EVENT_NOT_FOUND, NOT_OWNER, NOT_MEMBER,
///   OWNER_CANNOT_LEAVE, INVALID_CODE, IMMUTABLE_FIELD,
///   NON_ZERO_BALANCE (7c).
EventFailure mapEventError(Object error) {
  if (error is EventFailure) return error;
  if (error is PostgrestException) {
    switch (error.message.trim()) {
      case 'EVENT_NOT_FOUND':
        return const EventNotFound();
      case 'NOT_OWNER' || 'IMMUTABLE_FIELD':
        return const NotEventOwner();
      case 'NOT_MEMBER':
        return const NotEventMember();
      case 'OWNER_CANNOT_LEAVE':
        return const OwnerCannotLeave();
      case 'NON_ZERO_BALANCE':
        return const LeaveWithOpenBalance();
      case 'INVALID_CODE':
        return const InvalidInviteCode(InviteCodeError.invalidCharacters);
      // A signed-out user never reaches these calls.
      case 'NOT_AUTHENTICATED':
        return UnknownEventFailure(error);
    }
    switch (error.code) {
      // check_violation, string too long, not null: the Dart validation
      // normally catches these first.
      case '23514' || '22001' || '23502':
        return const InvalidEventInput([]);
      // .single() found no row (deleted or not visible under RLS).
      case 'PGRST116':
        return const EventNotFound();
      // RLS / privilege violation.
      case '42501':
        return const NotEventOwner();
    }
  }
  if (error is SocketException || error is TimeoutException) {
    return const NetworkEventFailure();
  }
  if (error is AuthRetryableFetchException) return const NetworkEventFailure();
  return UnknownEventFailure(error);
}
