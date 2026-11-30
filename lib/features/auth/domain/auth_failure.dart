import '../../../core/domain_failure.dart';

sealed class AuthFailure implements DomainFailure {
  const AuthFailure();
}

final class InvalidCredentials extends AuthFailure {
  const InvalidCredentials();
}

final class EmailAlreadyUsed extends AuthFailure {
  const EmailAlreadyUsed();
}

final class WeakPassword extends AuthFailure {
  const WeakPassword();
}

final class SamePassword extends AuthFailure {
  const SamePassword();
}

final class SessionEnded extends AuthFailure {
  const SessionEnded();
}

final class InvalidFullName extends AuthFailure {
  const InvalidFullName();
}

final class TooManyAttempts extends AuthFailure {
  const TooManyAttempts();
}

final class EmailConfirmationRequired extends AuthFailure {
  const EmailConfirmationRequired();
}

final class NetworkFailure extends AuthFailure {
  const NetworkFailure();
}

final class UnknownAuthFailure extends AuthFailure {
  const UnknownAuthFailure([this.cause]);

  final Object? cause;
}

const minPasswordLength = 8;
