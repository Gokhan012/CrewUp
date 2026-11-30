import 'dart:async';

import '../../../core/logging/app_logger.dart';
import '../domain/app_user.dart';
import '../domain/auth_failure.dart';
import 'auth_repository.dart';
import 'fake_auth_seed.dart';
import 'fake_user_store.dart';
import 'session_store.dart';

/// In-memory [AuthRepository]. Data is lost on restart; with [sessions]
/// the signed-in user's id is remembered and restored at the next start
/// (if that user still exists, i.e. is a seeded one).
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({
    this.delay = const Duration(milliseconds: 700),
    FakeUserStore? store,
    SessionStore? sessions,
  }) : _store = store ?? FakeUserStore(),
       _sessions = sessions,
       _restored = sessions == null;

  /// Artificial latency on every call, so loading states are visible.
  final Duration delay;

  final FakeUserStore _store;

  /// Null: nothing is remembered (most tests).
  final SessionStore? _sessions;
  final _changes = StreamController<AppUser?>.broadcast();
  final _ended = StreamController<void>.broadcast();
  AppUser? _currentUser;
  int _nextId = 1;
  bool _restored;
  Future<void>? _restoring;

  static const _tag = 'AUTH';

  /// As stored, so a profile edit shows here too.
  @override
  AppUser? get currentUser {
    final user = _currentUser;
    return user == null ? null : _store.byId(user.id) ?? user;
  }

  @override
  Stream<AppUser?> authStateChanges() => _changes.stream;

  @override
  bool get isRestored => _restored;

  @override
  Future<void> restoreSession() => _restoring ??= _restore();

  Future<void> _restore() async {
    final sessions = _sessions;
    if (sessions == null) return;
    try {
      final id = await sessions.readUserId();
      // A sign-in during the read wins.
      if (id != null && _currentUser == null) {
        final user = _store.byId(id);
        if (user == null) {
          // E.g. signed up in an earlier run: fake data is in memory only.
          AppLogger.info(_tag, 'auth.restore unknown user, forgotten');
          await sessions.clear();
        } else {
          AppLogger.info(_tag, 'auth.restore ok');
          _setUser(user);
        }
      }
    } catch (error, stack) {
      AppLogger.error(_tag, 'auth.restore', error, stack);
    } finally {
      _restored = true;
    }
  }

  @override
  Stream<void> sessionEnded() => _ended.stream;

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(delay);
    final account = _find(email);
    if (account == null || account.password != password) {
      throw const InvalidCredentials();
    }
    await _remember(account.user.id);
    _setUser(account.user);
    return account.user;
  }

  @override
  Future<AppUser> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(delay);
    if (password.length < minPasswordLength) throw const WeakPassword();
    if (_find(email) != null) throw const EmailAlreadyUsed();
    final user = AppUser(
      id: 'new-user-${_nextId++}',
      fullName: fullName.trim(),
      email: _normalize(email),
    );
    _store.add(FakeAccount(user, password));
    await _remember(user.id);
    _setUser(user);
    return user;
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    await Future<void>.delayed(delay);
  }

  @override
  Future<void> changePassword(String newPassword) async {
    await Future<void>.delayed(delay);
    final user = _currentUser;
    final account = user == null ? null : _store.accountById(user.id);
    if (account == null) {
      await expireSession();
      throw const SessionEnded();
    }
    if (newPassword.length < minPasswordLength) throw const WeakPassword();
    if (newPassword == account.password) throw const SamePassword();
    _store.update(FakeAccount(account.user, newPassword));
  }

  @override
  Future<void> signOut() async {
    await Future<void>.delayed(delay);
    await _forget();
    _setUser(null);
  }

  /// Simulates a session the backend no longer accepts (expired refresh
  /// token, deleted user): signs out locally and emits [sessionEnded].
  Future<void> expireSession() async {
    AppLogger.warn(_tag, 'auth.session ended reason=expired');
    await _forget();
    _ended.add(null);
    _setUser(null);
  }

  FakeAccount? _find(String email) => _store.byEmail(_normalize(email));

  // E-mail addresses are ASCII, so plain lowercasing is safe here.
  String _normalize(String email) => email.trim().toLowerCase();

  void _setUser(AppUser? user) {
    _currentUser = user;
    _changes.add(user);
  }

  /// Storage errors never block signing in or out.
  Future<void> _remember(String userId) async {
    try {
      await _sessions?.writeUserId(userId);
    } catch (error, stack) {
      AppLogger.error(_tag, 'auth.session.write', error, stack);
    }
  }

  Future<void> _forget() async {
    try {
      await _sessions?.clear();
    } catch (error, stack) {
      AppLogger.error(_tag, 'auth.session.clear', error, stack);
    }
  }

  void dispose() {
    _changes.close();
    _ended.close();
  }
}
