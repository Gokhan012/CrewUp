import 'dart:async';
import 'dart:io';

import 'package:etkinlik_organizatoru/core/domain_failure.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_failure.dart';
import 'package:etkinlik_organizatoru/core/logging/app_logger.dart';
import 'package:etkinlik_organizatoru/core/logging/boot_check.dart';
import 'package:etkinlik_organizatoru/core/logging/redact.dart';
import 'package:etkinlik_organizatoru/core/logging/supabase_error_describer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('redact', () {
    test('JWT', () {
      const jwt = 'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjMifQ.abc_DEF-123xyz';
      expect(redact('token $jwt end'), 'token <jwt> end');
    });

    test('Supabase keys', () {
      expect(
        redact('key sb_publishable_AbCdEf123456_xyz-789 here'),
        'key sb_*** here',
      );
      expect(redact('sb_secret_abcdefghij'), 'sb_***');
      expect(redact('sb_abcdefghijklmnopqrstuvwxyz'), 'sb_***');
      // Short identifiers are not keys.
      expect(redact('sb_ok'), 'sb_ok');
    });

    test('secret fields', () {
      expect(redact('password=hunter22 next'), 'password=*** next');
      expect(redact('{"password": "p@ss w"}'), '{"password": ***}');
      expect(redact('apikey: abc123'), 'apikey: ***');
      expect(redact('Authorization: Bearer abc.def'), 'Authorization: ***');
      expect(
        redact('access_token=a1&refresh_token=b2'),
        'access_token=***&refresh_token=***',
      );
      expect(redact('{"password":"x"}'), isNot(contains('"x"')));
    });

    test('e-mail keeps first character and domain', () {
      expect(
        redact('user ayse.kaya@example.com.tr'),
        'user a***@example.com.tr',
      );
    });

    test('plain text unchanged', () {
      const line = '[EO][AUTH][INFO] op=auth.signUp statusCode=500';
      expect(redact(line), line);
    });
  });

  group('describeError', () {
    test('AuthApiException', () {
      final d = describeError(
        const AuthApiException(
          'Database error saving new user',
          statusCode: '500',
          code: 'unexpected_failure',
        ),
      );
      expect(d.type, 'AuthApiException');
      expect(d.fields, {
        'statusCode': '500',
        'code': 'unexpected_failure',
        'message': 'Database error saving new user',
      });
      expect(d.hint, isNull);
      expect(d.stackFrames, isEmpty);
    });

    test('AuthWeakPasswordException has reasons', () {
      final d = describeError(
        AuthWeakPasswordException(
          message: 'weak',
          statusCode: '422',
          reasons: const ['length', 'characters'],
        ),
      );
      expect(d.fields['code'], 'weak_password');
      expect(d.fields['reasons'], 'length,characters');
    });

    test('AuthRetryableFetchException is a network error', () {
      final d = describeError(AuthRetryableFetchException(message: 'x'));
      expect(d.hint, networkHint);
    });

    test('PostgrestException', () {
      final d = describeError(
        const PostgrestException(
          message: 'NOT_OWNER',
          code: 'P0001',
          details: 'd',
          hint: 'h',
        ),
      );
      expect(d.fields, {
        'code': 'P0001',
        'message': 'NOT_OWNER',
        'details': 'd',
        'hint': 'h',
      });
    });

    test('StorageException', () {
      final d = describeError(
        const StorageException('nope', statusCode: '403', error: 'denied'),
      );
      expect(d.fields, {
        'statusCode': '403',
        'error': 'denied',
        'message': 'nope',
      });
    });

    test('SocketException', () {
      final d = describeError(
        const SocketException(
          'Failed host lookup',
          osError: OSError('No address associated with hostname', 7),
        ),
      );
      expect(d.type, 'SocketException');
      expect(d.hint, networkHint);
      expect(d.fields['message'], 'Failed host lookup');
      expect(d.fields['osError'], contains('No address associated'));
      expect(d.summary, startsWith('NETWORK:'));
    });

    test('TimeoutException', () {
      final d = describeError(TimeoutException('slow'));
      expect(d.hint, networkHint);
    });

    test('anything else: toString and at most 8 frames', () {
      final stack = StackTrace.fromString(
        List.generate(20, (i) => '#$i frame$i').join('\n'),
      );
      final d = describeError(StateError('boom'), stack);
      expect(d.fields['error'], contains('boom'));
      expect(d.stackFrames, hasLength(8));
      expect(d.stackFrames.first, '#0 frame0');
    });
  });

  group('AppLogger', () {
    setUp(AppLogger.clear);
    tearDown(() => AppLogger.releaseMode = kReleaseMode);

    test('ring buffer keeps the last 200 lines', () {
      for (var i = 0; i < 250; i++) {
        AppLogger.info('TEST', 'line $i');
      }
      final recent = AppLogger.recent;
      expect(recent, hasLength(AppLogger.capacity));
      expect(recent.first, contains('line 50'));
      expect(recent.last, contains('line 249'));
    });

    test('error line has prefix, operation and fields, redacted', () {
      AppLogger.error(
        'AUTH',
        'auth.signUp',
        const AuthApiException(
          'User ayse@example.com already registered',
          statusCode: '422',
          code: 'user_already_exists',
        ),
      );
      final line = AppLogger.recent.single;
      expect(line, startsWith('[EO][AUTH][ERROR] '));
      expect(line, contains('op=auth.signUp'));
      expect(line, contains('statusCode=422'));
      expect(line, contains('code=user_already_exists'));
      expect(line, contains('a***@example.com'));
      expect(line, isNot(contains('ayse@')));
      expect(AppLogger.lastErrorSummary, contains('code=user_already_exists'));
    });

    test('release mode: only error lines, no details or stack', () {
      AppLogger.releaseMode = true;
      AppLogger.info('AUTH', 'auth.signUp start');
      AppLogger.error(
        'X',
        'x.op',
        StateError('secret detail'),
        StackTrace.fromString('#0 a\n#1 b'),
      );
      final recent = AppLogger.recent;
      expect(recent, hasLength(1));
      expect(recent.single, contains('op=x.op type=StateError'));
      expect(recent.single, isNot(contains('secret detail')));
      expect(AppLogger.lastErrorSummary, isNull);
    });
  });

  group('AppLogger summary rule', () {
    var clock = DateTime(2026, 11, 27, 12);
    setUp(() {
      AppLogger.clear();
      clock = DateTime(2026, 11, 27, 12);
      AppLogger.now = () => clock;
    });
    tearDown(AppLogger.clear);

    const raw = PostgrestException(
      message: 'permission denied for ayse@example.com',
      code: '42501',
    );

    test('a mapped failure right after the raw error keeps its summary', () {
      AppLogger.error('EVENTS', 'events.watch', raw);
      clock = clock.add(const Duration(milliseconds: 5));
      AppLogger.error(
        'REALTIME',
        'realtime.refresh',
        const UnknownEventFailure(raw),
      );
      expect(AppLogger.lastErrorSummary, contains('PostgrestException'));
      expect(AppLogger.lastErrorSummary, contains('code=42501'));
      // Both lines stay in the buffer; the mapped one one level lower.
      final heads = AppLogger.recent.where((l) => l.contains('op=')).toList();
      expect(heads, hasLength(2));
      expect(heads[0], startsWith('[EO][EVENTS][ERROR] '));
      expect(heads[1], startsWith('[EO][REALTIME][WARN] '));
      expect(heads[1], contains('UnknownEventFailure'));
    });

    test('a mapped failure alone sets the summary', () {
      AppLogger.error('EVENTS', 'events.join', const EventNotFound());
      expect(AppLogger.lastErrorSummary, contains('EventNotFound'));
    });

    test('a mapped failure long after a raw error sets the summary', () {
      AppLogger.error('EVENTS', 'events.watch', raw);
      clock = clock.add(AppLogger.pairWindow + const Duration(seconds: 1));
      AppLogger.error('EVENTS', 'events.join', const EventNotFound());
      expect(AppLogger.lastErrorSummary, contains('EventNotFound'));
    });

    test('a later raw error replaces the summary', () {
      AppLogger.error('EVENTS', 'events.join', const EventNotFound());
      AppLogger.error('EVENTS', 'events.watch', raw);
      AppLogger.error(
        'ALBUM',
        'album.upload',
        const StorageException('too big', statusCode: '413'),
      );
      expect(AppLogger.lastErrorSummary, contains('StorageException'));
      expect(AppLogger.lastErrorSummary, contains('statusCode=413'));
    });

    test('redaction applies to both kinds of summary', () {
      AppLogger.error('EVENTS', 'events.watch', raw);
      expect(AppLogger.lastErrorSummary, contains('a***@example.com'));
      expect(AppLogger.lastErrorSummary, isNot(contains('ayse@')));

      AppLogger.clear();
      AppLogger.now = () => clock;
      AppLogger.error('X', 'x.op', _MailFailure());
      expect(AppLogger.lastErrorSummary, contains('a***@example.com'));
      expect(AppLogger.lastErrorSummary, isNot(contains('ayse@')));
      expect(AppLogger.recent, everyElement(isNot(contains('ayse@'))));
    });

    test('release mode is unchanged for mapped failures', () {
      AppLogger.releaseMode = true;
      addTearDown(() => AppLogger.releaseMode = kReleaseMode);
      AppLogger.error('EVENTS', 'events.join', const EventNotFound());
      expect(AppLogger.recent.single, contains('[EO][EVENTS][ERROR]'));
      expect(AppLogger.recent.single, contains('type=EventNotFound'));
      expect(AppLogger.lastErrorSummary, isNull);
    });
  });

  group('BootConfigReport', () {
    test('good config', () {
      final r = BootConfigReport(
        'https://abcdefgh.supabase.co',
        'sb_publishable_123456',
      );
      expect(r.host, 'abcdefgh.supabase.co');
      expect(r.urlOk, isTrue);
      expect(r.keyOk, isTrue);
      expect(r.keyLength, 21);
      expect(r.placeholder, isFalse);
    });

    test('bad config', () {
      final r = BootConfigReport('http://localhost:54321', 'eyJabc');
      expect(r.urlOk, isFalse);
      expect(r.keyOk, isFalse);
      expect(
        BootConfigReport('https://your-project.supabase.co', 'x').placeholder,
        isTrue,
      );
    });
  });
}

class _MailFailure implements DomainFailure {
  @override
  String toString() => 'failure for ayse@example.com';
}
