import 'dart:math';

import 'package:etkinlik_organizatoru/features/events/domain/event_failure.dart';
import 'package:etkinlik_organizatoru/features/events/domain/invite_code.dart';
import 'package:flutter_test/flutter_test.dart';

Matcher _invalid(InviteCodeError reason) =>
    throwsA(isA<InvalidInviteCode>().having((e) => e.reason, 'reason', reason));

void main() {
  group('alphabet', () {
    test('has no look-alikes', () {
      for (final c in ['0', 'O', '1', 'I', 'L']) {
        expect(InviteCode.alphabet.contains(c), isFalse, reason: c);
      }
    });

    test('is upper-case ASCII letters and digits 2-9 without duplicates', () {
      expect(RegExp(r'^[A-Z2-9]+$').hasMatch(InviteCode.alphabet), isTrue);
      expect(InviteCode.alphabet.split('').toSet(), hasLength(31));
    });
  });

  group('generate', () {
    test('6 characters from the alphabet', () {
      final random = Random(42);
      for (var i = 0; i < 500; i++) {
        final code = InviteCode.generate(random);
        expect(code, hasLength(6));
        expect(
          code.split('').every(InviteCode.alphabet.contains),
          isTrue,
          reason: code,
        );
      }
    });

    test('deterministic with a seeded random', () {
      expect(InviteCode.generate(Random(7)), InviteCode.generate(Random(7)));
    });

    test('generateUnique retries while a code is taken', () {
      final taken = InviteCode.generate(Random(3));
      var calls = 0;
      final code = InviteCode.generateUnique(Random(3), (c) {
        calls++;
        return c == taken;
      });
      expect(code, isNot(taken));
      expect(calls, 2);
    });

    test('generateUnique gives up after maxAttempts', () {
      expect(
        () => InviteCode.generateUnique(Random(1), (_) => true, maxAttempts: 3),
        throwsStateError,
      );
    });
  });

  group('normalize', () {
    test('upper-cases and removes spaces', () {
      expect(InviteCode.normalize('pkn4x7'), 'PKN4X7');
      expect(InviteCode.normalize('  Pk n4 X7 '), 'PKN4X7');
    });

    test('empty input', () {
      expect(
        () => InviteCode.normalize('   '),
        _invalid(InviteCodeError.empty),
      );
    });

    test('look-alikes and other characters are invalid', () {
      for (final input in [
        'PKN0X7',
        'PKNOX7',
        'PKN1X7',
        'PKNIX7',
        'pknlx7',
        'PKN-X7',
        'PKNıX7',
        'PKNiX7',
        'PKNŞX7',
      ]) {
        expect(
          () => InviteCode.normalize(input),
          _invalid(InviteCodeError.invalidCharacters),
          reason: input,
        );
      }
    });

    test('wrong length', () {
      expect(
        () => InviteCode.normalize('PKN4X'),
        _invalid(InviteCodeError.wrongLength),
      );
      expect(
        () => InviteCode.normalize('PKN4X72'),
        _invalid(InviteCodeError.wrongLength),
      );
    });
  });
}
