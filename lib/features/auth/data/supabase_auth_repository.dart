import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/logging/app_logger.dart';

import '../domain/app_user.dart';
import '../domain/auth_failure.dart';
import '../domain/password_recovery.dart';
import 'auth_repository.dart';
import 'supabase_auth_mapping.dart';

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

  static const refreshWait = Duration(seconds: 8);

  final _ended = StreamController<void>.broadcast();
  bool _restored = false;
  Future<void>? _restoring;

  @override
  AppUser? get currentUser => _toAppUser(_auth.currentUser);

  @override
  Stream<AppUser?> authStateChanges() => _auth.onAuthStateChange
      .map((state) => _toAppUser(state.session?.user))
      .handleError(
        (Object error, StackTrace stack) =>
            AppLogger.error(_tag, 'auth.stateChange', error, stack),
      );

  @override
  bool get isRestored => _restored || _auth.currentSession?.isExpired != true;

  @override
  Future<void> restoreSession() => _restoring ??= _restore();

  Future<void> _restore() async {
    try {
      if (_auth.currentSession?.isExpired ?? false) {
        AppLogger.info(_tag, 'auth.restore waiting for refresh');
        await _auth.onAuthStateChange
            .firstWhere(
              (s) =>
                  s.event == AuthChangeEvent.tokenRefreshed ||
                  s.event == AuthChangeEvent.signedOut,
            )
            .timeout(refreshWait);
      }
    } catch (error, stack) {
      AppLogger.error(_tag, 'auth.restore', error, stack);
    } finally {
      _restored = true;
    }
    final session = _auth.currentSession;
    if (session != null && !session.isExpired) unawaited(_checkUser());
  }

  Future<void> _checkUser() async {
    try {
      await _auth.getUser();
    } catch (error, stack) {
      AppLogger.error(_tag, 'auth.checkUser', error, stack);
      if (!isSessionRejected(error)) return;
      await _endSession();
    }
  }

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
        data: {'full_name': fullName.trim()},
      );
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

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: PasswordResetLink.url,
      );
    } catch (error, stack) {
      AppLogger.error(_tag, 'auth.sendPasswordReset', error, stack);
      throw mapAuthError(error);
    }
  }

  @override
  Stream<PasswordRecoveryEvent> passwordRecovery() =>
      _auth.onAuthStateChange.transform(
        StreamTransformer.fromHandlers(
          handleData: (state, sink) {
            if (state.event != AuthChangeEvent.passwordRecovery) return;
            AppLogger.info(_tag, 'auth.recovery started');
            sink.add(PasswordRecoveryEvent.started);
          },
          handleError: (error, stack, sink) {
            if (!isResetLinkError(error)) return;
            AppLogger.error(_tag, 'auth.recovery.link', error, stack);
            sink.add(PasswordRecoveryEvent.linkFailed);
          },
        ),
      );

  @override
  Future<void> resetPassword(String newPassword) async {
    await changePassword(newPassword);
    try {
      await _auth.signOut(scope: SignOutScope.others);
    } catch (error, stack) {
      AppLogger.error(_tag, 'auth.signOut.others', error, stack);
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
