import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/event_failure.dart';
import '../domain/invite_code.dart';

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
      case 'NOT_AUTHENTICATED':
        return UnknownEventFailure(error);
    }
    switch (error.code) {
      case '23514' || '22001' || '23502':
        return const InvalidEventInput([]);
      case 'PGRST116':
        return const EventNotFound();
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
