import 'package:etkinlik_organizatoru/features/auth/presentation/auth_strings.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/auth_validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('fullName', () {
    test('empty or blank is required', () {
      expect(AuthValidators.fullName(null), AuthStrings.fullNameRequired);
      expect(AuthValidators.fullName('   '), AuthStrings.fullNameRequired);
    });

    test('Turkish name is valid', () {
      expect(AuthValidators.fullName('Şule Işık'), isNull);
    });
  });

  group('email', () {
    test('empty is required', () {
      expect(AuthValidators.email(''), AuthStrings.emailRequired);
      expect(AuthValidators.email(null), AuthStrings.emailRequired);
    });

    test('invalid formats are rejected', () {
      for (final value in [
        'ece',
        'ece@',
        'ece@ornek',
        '@ornek.com',
        'e ce@ornek.com',
      ]) {
        expect(
          AuthValidators.email(value),
          AuthStrings.emailInvalid,
          reason: value,
        );
      }
    });

    test('valid address, surrounding spaces ignored', () {
      expect(AuthValidators.email('  ece@ornek.com '), isNull);
    });
  });

  group('passwords', () {
    test('login password only has to be filled in', () {
      expect(AuthValidators.loginPassword(''), AuthStrings.passwordRequired);
      expect(AuthValidators.loginPassword('x'), isNull);
    });

    test('new password needs at least 8 characters', () {
      expect(AuthValidators.newPassword(''), AuthStrings.passwordRequired);
      expect(
        AuthValidators.newPassword('1234567'),
        AuthStrings.passwordTooShort,
      );
      expect(AuthValidators.newPassword('12345678'), isNull);
    });

    test('repeat must match', () {
      expect(
        AuthValidators.passwordRepeat('', 'Test1234'),
        AuthStrings.passwordRepeatRequired,
      );
      expect(
        AuthValidators.passwordRepeat('Test12345', 'Test1234'),
        AuthStrings.passwordsDontMatch,
      );
      expect(AuthValidators.passwordRepeat('Test1234', 'Test1234'), isNull);
    });
  });

  test('terms must be accepted', () {
    expect(AuthValidators.termsAccepted(false), AuthStrings.termsRequired);
    expect(AuthValidators.termsAccepted(null), AuthStrings.termsRequired);
    expect(AuthValidators.termsAccepted(true), isNull);
  });
}
