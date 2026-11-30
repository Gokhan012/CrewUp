import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/app_user.dart';
import '../domain/auth_failure.dart';

/// Maps a Supabase Auth error to an [AuthFailure]; raw messages are never
/// shown to the user.
AuthFailure mapAuthError(Object error) {
  if (error is AuthFailure) return error;
  if (error is AuthRetryableFetchException ||
      error is SocketException ||
      error is TimeoutException) {
    return const NetworkFailure();
  }
  if (error is AuthWeakPasswordException) return const WeakPassword();
  if (error is AuthSessionMissingException) return const SessionEnded();
  if (error is AuthException) {
    switch (error.code) {
      case 'same_password':
        return const SamePassword();
      case 'invalid_credentials':
        return const InvalidCredentials();
      case 'user_already_exists' || 'email_exists':
        return const EmailAlreadyUsed();
      case 'weak_password':
        return const WeakPassword();
      case 'over_request_rate_limit' || 'over_email_send_rate_limit':
        return const TooManyAttempts();
      case 'email_not_confirmed':
        return const EmailConfirmationRequired();
    }
    if (error.statusCode == '429') return const TooManyAttempts();
    // Older servers send no code for a wrong e-mail/password.
    if (error.message.toLowerCase().contains('invalid login credentials')) {
      return const InvalidCredentials();
    }
  }
  return UnknownAuthFailure(error);
}

/// The signed-in user from the auth session: the name comes from the
/// sign-up metadata (fallback: the e-mail before "@").
AppUser appUserFromAuth({
  required String id,
  String? email,
  Map<String, dynamic>? metadata,
}) {
  final name = (metadata?['full_name'] as String?)?.trim() ?? '';
  final mail = email ?? '';
  return AppUser(
    id: id,
    fullName: name.isNotEmpty ? name : mail.split('@').first,
    email: mail,
  );
}

/// A row of `profiles` (id, full_name, avatar_url, created_at). Profiles
/// hold no e-mail; [email] is filled in only for the current user.
AppUser appUserFromProfileRow(Map<String, dynamic> row, {String email = ''}) =>
    AppUser(
      id: row['id'] as String,
      fullName: (row['full_name'] as String?) ?? '',
      email: email,
      avatarUrl: row['avatar_url'] as String?,
    );

/// What a profile save sends: only the name, trimmed. There is no avatar
/// storage yet, so `avatar_url` is never written.
Map<String, dynamic> profileUpdateRow({required String fullName}) => {
  'full_name': fullName.trim(),
};

/// Maps an error of a profile save to an [AuthFailure].
AuthFailure mapProfileError(Object error) {
  if (error is PostgrestException) {
    switch (error.code) {
      // Expired or invalid JWT.
      case 'PGRST301' || 'PGRST303':
        return const SessionEnded();
      // check_violation, not_null_violation, string too long.
      case '23514' || '23502' || '22001':
        return const InvalidFullName();
    }
  }
  return mapAuthError(error);
}

/// The session ended without the user signing out: its refresh token was
/// rejected (expired, invalid, user deleted) or the saved session was
/// unusable.
bool isInvoluntarySignOut(AuthChangeEvent event, SignOutReason? reason) =>
    event == AuthChangeEvent.signedOut &&
    (reason == SignOutReason.sessionExpired ||
        reason == SignOutReason.sessionMissing);

/// The server rejected a valid-looking session: the user was deleted or
/// the session revoked. Network errors are not rejections (offline keeps
/// the user signed in).
bool isSessionRejected(Object error) =>
    error is AuthException &&
    error is! AuthRetryableFetchException &&
    const {'401', '403', '404'}.contains(error.statusCode);

/// A call of the signed-in user failed because there is no valid session.
bool isSessionGone(Object error) =>
    error is AuthSessionMissingException || isSessionRejected(error);
