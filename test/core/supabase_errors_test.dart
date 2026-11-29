import 'dart:async';
import 'dart:io';

import 'package:etkinlik_organizatoru/features/auth/data/supabase_auth_mapping.dart';
import 'package:etkinlik_organizatoru/features/auth/domain/auth_failure.dart';
import 'package:etkinlik_organizatoru/features/events/data/supabase_event_errors.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('auth errors', () {
    test('codes', () {
      expect(
        mapAuthError(
          const AuthApiException(
            'Invalid login credentials',
            statusCode: '400',
            code: 'invalid_credentials',
          ),
        ),
        isA<InvalidCredentials>(),
      );
      expect(
        mapAuthError(const AuthApiException('x', code: 'user_already_exists')),
        isA<EmailAlreadyUsed>(),
      );
      expect(
        mapAuthError(const AuthApiException('x', code: 'email_exists')),
        isA<EmailAlreadyUsed>(),
      );
      expect(
        mapAuthError(
          AuthWeakPasswordException(
            message: 'weak',
            statusCode: '422',
            reasons: const ['length'],
          ),
        ),
        isA<WeakPassword>(),
      );
      expect(
        mapAuthError(
          const AuthApiException('x', code: 'over_request_rate_limit'),
        ),
        isA<TooManyAttempts>(),
      );
      expect(
        mapAuthError(const AuthApiException('x', statusCode: '429')),
        isA<TooManyAttempts>(),
      );
      expect(
        mapAuthError(const AuthApiException('x', code: 'email_not_confirmed')),
        isA<EmailConfirmationRequired>(),
      );
    });

    test('old servers without a code', () {
      expect(
        mapAuthError(
          const AuthApiException(
            'Invalid login credentials',
            statusCode: '400',
          ),
        ),
        isA<InvalidCredentials>(),
      );
    });

    test('network and unknown', () {
      expect(
        mapAuthError(AuthRetryableFetchException()),
        isA<NetworkFailure>(),
      );
      expect(
        mapAuthError(const SocketException('offline')),
        isA<NetworkFailure>(),
      );
      expect(mapAuthError(TimeoutException('slow')), isA<NetworkFailure>());
      expect(
        mapAuthError(const AuthApiException('?')),
        isA<UnknownAuthFailure>(),
      );
      expect(mapAuthError(const EmailAlreadyUsed()), isA<EmailAlreadyUsed>());
    });
  });

  group('event errors', () {
    EventFailure raised(String code) =>
        mapEventError(PostgrestException(message: code, code: 'P0001'));

    test('stable codes from the SQL functions', () {
      expect(raised('EVENT_NOT_FOUND'), isA<EventNotFound>());
      expect(raised('NOT_OWNER'), isA<NotEventOwner>());
      expect(raised('IMMUTABLE_FIELD'), isA<NotEventOwner>());
      expect(raised('NOT_MEMBER'), isA<NotEventMember>());
      expect(raised('OWNER_CANNOT_LEAVE'), isA<OwnerCannotLeave>());
      expect(raised('NON_ZERO_BALANCE'), isA<LeaveWithOpenBalance>());
      expect(raised('INVALID_CODE'), isA<InvalidInviteCode>());
      expect(raised('NOT_AUTHENTICATED'), isA<UnknownEventFailure>());
    });

    test('postgres and PostgREST codes', () {
      EventFailure pg(String code) =>
          mapEventError(PostgrestException(message: 'x', code: code));
      expect(pg('23514'), isA<InvalidEventInput>());
      expect(pg('22001'), isA<InvalidEventInput>());
      expect(pg('PGRST116'), isA<EventNotFound>());
      expect(pg('42501'), isA<NotEventOwner>());
      expect(pg('XX000'), isA<UnknownEventFailure>());
    });

    test('network, passthrough and unknown', () {
      expect(
        mapEventError(const SocketException('offline')),
        isA<NetworkEventFailure>(),
      );
      expect(mapEventError(const EventNotFound()), isA<EventNotFound>());
      expect(mapEventError(StateError('?')), isA<UnknownEventFailure>());
    });
  });
}
