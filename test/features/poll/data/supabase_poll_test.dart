import 'dart:async';
import 'dart:io';

import 'package:etkinlik_organizatoru/features/poll/data/poll_rows.dart';
import 'package:etkinlik_organizatoru/features/poll/data/supabase_poll_errors.dart';
import 'package:etkinlik_organizatoru/features/poll/domain/poll.dart';
import 'package:etkinlik_organizatoru/features/poll/domain/poll_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('poll errors', () {
    PollFailure raised(String code) =>
        mapPollError(PostgrestException(message: code, code: 'P0001'));
    TimeOptionError? reason(PollFailure f) =>
        f is InvalidTimeOption ? f.reason : null;

    test('stable codes from the SQL functions', () {
      expect(raised('EVENT_NOT_FOUND'), isA<PollItemNotFound>());
      expect(raised('OPTION_NOT_FOUND'), isA<PollItemNotFound>());
      expect(raised('NOT_OWNER'), isA<PollOwnerOnly>());
      expect(raised('NOT_MEMBER'), isA<PollMembersOnly>());
      expect(raised('POLL_CLOSED'), isA<PollClosed>());
      expect(reason(raised('INVALID_TIME')), TimeOptionError.inPast);
      expect(reason(raised('DUPLICATE_OPTION')), TimeOptionError.duplicate);
      expect(reason(raised('TOO_MANY_OPTIONS')), TimeOptionError.tooMany);
      expect(raised('NOT_AUTHENTICATED'), isA<UnknownPollFailure>());
      expect(raised('SOMETHING_NEW'), isA<UnknownPollFailure>());
    });

    test('PostgREST, network, passthrough and unknown', () {
      expect(
        mapPollError(const PostgrestException(message: 'x', code: 'PGRST116')),
        isA<PollItemNotFound>(),
      );
      expect(
        mapPollError(const SocketException('offline')),
        isA<PollNetworkFailure>(),
      );
      expect(mapPollError(TimeoutException('slow')), isA<PollNetworkFailure>());
      expect(
        mapPollError(AuthRetryableFetchException()),
        isA<PollNetworkFailure>(),
      );
      expect(mapPollError(const PollClosed()), isA<PollClosed>());
      expect(mapPollError(StateError('?')), isA<UnknownPollFailure>());
    });
  });

  group('poll rows', () {
    test('option: UTC becomes local, minute precision', () {
      final option = PollRows.option({
        'id': 'o1',
        'event_id': 'e1',
        'starts_at': '2026-12-05T08:30:00+00:00',
        'created_by': 'u1',
        'created_at': '2026-11-20T07:30:12.345+00:00',
      });
      expect(option.id, 'o1');
      expect(option.eventId, 'e1');
      expect(option.createdBy, 'u1');
      expect(option.startsAt, DateTime.utc(2026, 12, 5, 8, 30).toLocal());
      expect(option.startsAt.isUtc, isFalse);
    });

    test('vote', () {
      final vote = PollRows.vote({
        'option_id': 'o1',
        'user_id': 'u2',
        'created_at': '2026-11-21T10:00:00+00:00',
      });
      expect(vote.optionId, 'o1');
      expect(vote.userId, 'u2');
      expect(vote.createdAt, DateTime.utc(2026, 11, 21, 10).toLocal());
    });
  });
}
