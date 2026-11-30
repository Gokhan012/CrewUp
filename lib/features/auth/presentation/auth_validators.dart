import '../domain/auth_failure.dart';
import 'auth_strings.dart';

abstract final class AuthValidators {
  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  static String? fullName(String? value) =>
      (value ?? '').trim().isEmpty ? AuthStrings.fullNameRequired : null;

  static String? email(String? value) {
    final email = (value ?? '').trim();
    if (email.isEmpty) return AuthStrings.emailRequired;
    if (!_emailPattern.hasMatch(email)) return AuthStrings.emailInvalid;
    return null;
  }

  static String? loginPassword(String? value) =>
      (value ?? '').isEmpty ? AuthStrings.passwordRequired : null;

  static String? newPassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return AuthStrings.passwordRequired;
    if (password.length < minPasswordLength) {
      return AuthStrings.passwordTooShort;
    }
    return null;
  }

  static String? passwordRepeat(String? value, String password) {
    final repeat = value ?? '';
    if (repeat.isEmpty) return AuthStrings.passwordRepeatRequired;
    if (repeat != password) return AuthStrings.passwordsDontMatch;
    return null;
  }

  static String? termsAccepted(bool? value) =>
      value == true ? null : AuthStrings.termsRequired;
}
