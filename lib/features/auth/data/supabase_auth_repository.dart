import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/logging/app_logger.dart';

import '../domain/app_user.dart';
import '../domain/auth_failure.dart';
import 'auth_repository.dart';
import 'supabase_auth_mapping.dart';

/// [AuthRepository] on Supabase Auth (e-mail + password). The session is
/// persisted by supabase_flutter, so it survives app restarts.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._auth);

  final GoTrueClient _auth;

  static const _tag = 'AUTH';

  static AppUser? _toAppUser(User? user) => user == null
      ? null
      : appUserFromAuth(
          id: user.id,
          email: user.email,
          metadata: user.userMetadata,
        );

  /// How long the splash waits for an expired access token to be
  /// refreshed; offline, the saved session is used as it is.
  static const refreshWait = Duration(seconds: 8);

  final _ended = StreamController<void>.broadcast();
  bool _restored = false;
  Future<void>? _restoring;

  @override
  AppUser? get currentUser => _toAppUser(_auth.currentUser);

  @override
  Stream<AppUser?> authStateChanges() => _auth.onAuthStateChange
      .map((state) => _toAppUser(state.session?.user))
      // Refresh failures (e.g. offline) arrive as stream errors; the
      // session stays, and supabase_flutter retries.
      .handleError(
        (Object error, StackTrace stack) =>
            AppLogger.error(_tag, 'auth.stateChange', error, stack),
      );

  /// Supabase.initialize (main) already loaded the saved session; only an
  /// expired access token still needs its refresh.
  @override
  bool get isRestored => _restored || _auth.currentSession?.isExpired != true;

  @override
  Future<void> restoreSession() => _restoring ??= _restore();

  Future<void> _restore() async {
    try {
      if (_auth.currentSession?.isExpired ?? false) {
        AppLogger.info(_tag, 'auth.restore waiting for refresh');
        // tokenRefreshed, or signedOut when the refresh token was rejected
        // (sessionEnded reports that).
        await _auth.onAuthStateChange
            .firstWhere(
              (s) =>
                  s.event == AuthChangeEvent.tokenRefreshed ||
                  s.event == AuthChangeEvent.signedOut,
            )
            .timeout(refreshWait);
      }
    } catch (error, stack) {
      // Offline or slow: keep the saved session.
      AppLogger.error(_tag, 'auth.restore', error, stack);
    } finally {
      _restored = true;
    }
    final session = _auth.currentSession;
    if (session != null && !session.isExpired) unawaited(_checkUser());
  }

  /// A deleted user's access token stays valid until it expires: ask the
  /// server once per start whether the user still exists.
  Future<void> _checkUser() async {
    try {
      await _auth.getUser();
    } catch (error, stack) {
      AppLogger.error(_tag, 'auth.checkUser', error, stack);
      if (!isSessionRejected(error)) return;
      await _endSession();
    }
  }

  /// The server no longer accepts the session: reports it and signs out
  /// locally.
  Future<void> _endSession() async {
    AppLogger.warn(_tag, 'auth.session ended reason=rejected');
    _ended.add(null);
    try {
      await _auth.signOut(scope: SignOutScope.local);
    } catch (error, stack) {
      AppLogger.error(_tag, 'auth.signOut.local', error, stack);
    }
  }

  @override
  Stream<void> sessionEnded() {
    final rejected = _auth.onAuthStateChange
        .where((s) => isInvoluntarySignOut(s.event, s.signOutReason))
        .map((s) {
          AppLogger.warn(
            _tag,
            'auth.session ended reason=${s.signOutReason?.name}',
          );
        })
        // Errors are logged by authStateChanges.
        .handleError((Object _) {});
    late final StreamController<void> controller;
    final subscriptions = <StreamSubscription<void>>[];
    controller = StreamController<void>(
      onListen: () => subscriptions.addAll([
        rejected.listen(controller.add),
        _ended.stream.listen(controller.add),
      ]),
      onCancel: () async {
        for (final s in subscriptions) {
          await s.cancel();
        }
      },
    );
    return controller.stream;
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    AppLogger.info(_tag, 'auth.signIn start');
    try {
      final response = await _auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final user =
          _toAppUser(response.user) ?? (throw const InvalidCredentials());
      AppLogger.info(_tag, 'auth.signIn ok');
      return user;
    } catch (error, stack) {
      AppLogger.error(_tag, 'auth.signIn', error, stack);
      throw mapAuthError(error);
    }
  }

  @override
  Future<AppUser> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    AppLogger.info(_tag, 'auth.signUp start');
    try {
      final response = await _auth.signUp(
        email: email.trim(),
        password: password,
        // The profile trigger (0001_profiles.sql) reads this.
        data: {'full_name': fullName.trim()},
      );
      // No session: "Confirm email" is on in the project.
      if (response.session == null) throw const EmailConfirmationRequired();
      final user =
          _toAppUser(response.user) ?? (throw const UnknownAuthFailure());
      AppLogger.info(_tag, 'auth.signUp ok');
      return user;
    } catch (error, stack) {
      AppLogger.error(_tag, 'auth.signUp', error, stack);
      throw mapAuthError(error);
    }
  }

  /// Sends the reset e-mail. Setting the new password inside the app (deep
  /// link back into it) is out of scope; the link opens Supabase's page.
  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.resetPasswordForEmail(email.trim());
    } catch (error, stack) {
      AppLogger.error(_tag, 'auth.sendPasswordReset', error, stack);
      throw mapAuthError(error);
    }
  }

  @override
  Future<void> changePassword(String newPassword) async {
    AppLogger.info(_tag, 'auth.changePassword start');
    try {
      await _auth.updateUser(UserAttributes(password: newPassword));
      AppLogger.info(_tag, 'auth.changePassword ok');
    } catch (error, stack) {
      AppLogger.error(_tag, 'auth.changePassword', error, stack);
      if (isSessionGone(error)) {
        await _endSession();
        throw const SessionEnded();
      }
      throw mapAuthError(error);
    }
  }

  @override
  Future<void> signOut() async {
    AppLogger.info(_tag, 'auth.signOut start');
    try {
      await _auth.signOut();
      AppLogger.info(_tag, 'auth.signOut ok');
    } catch (error, stack) {
      AppLogger.error(_tag, 'auth.signOut', error, stack);
      throw mapAuthError(error);
    }
  }
}
