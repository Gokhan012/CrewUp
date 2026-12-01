import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase_network.dart';
import '../domain/app_user.dart';
import '../domain/auth_failure.dart';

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
    if (error.message.toLowerCase().contains('invalid login credentials')) {
      return const InvalidCredentials();
    }
  }
  return UnknownAuthFailure(error);
}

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

AppUser appUserFromProfileRow(Map<String, dynamic> row, {String email = ''}) =>
    AppUser(
      id: row['id'] as String,
      fullName: (row['full_name'] as String?) ?? '',
      email: email,
      avatarUrl: row['avatar_url'] as String?,
    );

Map<String, dynamic> profileUpdateRow({
  required String fullName,
  String? Function()? avatarPath,
}) => {
  'full_name': fullName.trim(),
  if (avatarPath != null) 'avatar_url': avatarPath(),
};

AuthFailure mapProfileError(Object error) {
  if (error is StorageException && isSupabaseNetworkError(error)) {
    return const NetworkFailure();
  }
  if (error is PostgrestException) {
    switch (error.code) {
      case 'PGRST301' || 'PGRST303':
        return const SessionEnded();
      case '23514' || '23502' || '22001':
        return const InvalidFullName();
    }
  }
  return mapAuthError(error);
}

bool isInvoluntarySignOut(AuthChangeEvent event, SignOutReason? reason) =>
    event == AuthChangeEvent.signedOut &&
    (reason == SignOutReason.sessionExpired ||
        reason == SignOutReason.sessionMissing);

bool isSessionRejected(Object error) =>
    error is AuthException &&
    error is! AuthRetryableFetchException &&
    const {'401', '403', '404'}.contains(error.statusCode);

bool isResetLinkError(Object error) {
  if (error is! AuthException) return false;
  const codes = {
    'access_denied',
    'otp_expired',
    'flow_state_expired',
    'flow_state_not_found',
    'bad_code_verifier',
  };
  return error is AuthPKCEGrantCodeExchangeError ||
      codes.contains(error.code) ||
      codes.contains(error.statusCode) ||
      error.message.startsWith('Code verifier could not be found');
}

bool isSessionGone(Object error) =>
    error is AuthSessionMissingException || isSessionRejected(error);
