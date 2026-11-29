import '../../../core/domain_failure.dart';

/// Errors an [AuthRepository] can throw. The Supabase implementation maps its
/// errors to the same set.
sealed class AuthFailure implements DomainFailure {
  const AuthFailure();
}

/// Unknown e-mail or wrong password (deliberately not told apart).
final class InvalidCredentials extends AuthFailure {
  const InvalidCredentials();
}

final class EmailAlreadyUsed extends AuthFailure {
  const EmailAlreadyUsed();
}

/// Password shorter than [minPasswordLength].
final class WeakPassword extends AuthFailure {
  const WeakPassword();
}

/// Too many attempts in a short time (server rate limit).
final class TooManyAttempts extends AuthFailure {
  const TooManyAttempts();
}

/// Sign-up worked but the backend wants the e-mail confirmed before the
/// first sign-in (only if "Confirm email" is turned on in Supabase).
final class EmailConfirmationRequired extends AuthFailure {
  const EmailConfirmationRequired();
}

final class NetworkFailure extends AuthFailure {
  const NetworkFailure();
}

final class UnknownAuthFailure extends AuthFailure {
  const UnknownAuthFailure([this.cause]);

  /// Original error, for debugging only; never shown to the user.
  final Object? cause;
}

/// Minimum password length, enforced by the sign-up form and the backend.
const minPasswordLength = 8;
