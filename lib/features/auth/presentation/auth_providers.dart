import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/app_config.dart';
import '../../../core/logging/app_logger.dart';
import '../data/auth_repository.dart';
import '../data/fake_auth_repository.dart';
import '../data/fake_user_store.dart';
import '../data/profile_repository.dart';
import '../data/session_store.dart';
import '../data/shared_preferences_session_store.dart';
import '../data/supabase_auth_repository.dart';
import '../data/supabase_profile_repository.dart';
import '../domain/app_user.dart';
import '../domain/auth_failure.dart';

/// Accounts shared by all fake repositories (fake mode and tests).
final fakeUserStoreProvider = Provider<FakeUserStore>((ref) => FakeUserStore());

/// Where fake mode remembers the signed-in user between runs. Tests
/// override the auth repository, so they never reach the plugin.
final sessionStoreProvider = Provider<SessionStore>(
  (ref) => SharedPreferencesSessionStore(),
);

/// The auth backend: Supabase Auth in Supabase mode, the fake otherwise.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (ref.watch(appConfigProvider).isSupabase) {
    return SupabaseAuthRepository(Supabase.instance.client.auth);
  }
  final repository = FakeAuthRepository(
    store: ref.watch(fakeUserStoreProvider),
    sessions: ref.watch(sessionStoreProvider),
  );
  ref.onDispose(repository.dispose);
  return repository;
});

/// The signed-in user, or null. Drives the router's auth redirect.
///
/// The auth session only knows the name given at sign-up; the profile row
/// (loaded after sign-in, replaced by an edit) wins over it.
final currentUserProvider = NotifierProvider<CurrentUserNotifier, AppUser?>(
  CurrentUserNotifier.new,
);

class CurrentUserNotifier extends Notifier<AppUser?> {
  /// My profile row, once known.
  AppUser? _profile;

  /// Bumped by every load and save: an older load must not win.
  int _version = 0;

  @override
  AppUser? build() {
    final repository = ref.watch(authRepositoryProvider);
    final subscription = repository.authStateChanges().listen(_onAuthUser);
    ref.onDispose(subscription.cancel);
    _profile = null;
    final user = repository.currentUser;
    if (user != null) unawaited(_loadProfile(user.id));
    return user;
  }

  void _onAuthUser(AppUser? user) {
    final signedIn = user != null && user.id != state?.id;
    if (signedIn || user == null) _profile = null;
    state = _withProfile(user);
    if (signedIn) unawaited(_loadProfile(user.id));
  }

  AppUser? _withProfile(AppUser? user) {
    final profile = _profile;
    if (user == null || profile == null || profile.id != user.id) return user;
    return user.copyWith(
      fullName: profile.fullName.isEmpty ? null : profile.fullName,
      avatarUrl: () => profile.avatarUrl,
    );
  }

  Future<void> _loadProfile(String userId) async {
    final version = ++_version;
    try {
      final profile = await ref
          .read(profileRepositoryProvider)
          .getProfile(userId);
      if (!ref.mounted || version != _version || profile == null) return;
      _profile = profile;
      state = _withProfile(state);
    } catch (error, stack) {
      // Offline: the name of the session stays.
      AppLogger.error('PROFILE', 'profile.load', error, stack);
    }
  }

  /// Saves my profile; the new name and photo show everywhere at once.
  /// Throws an `AuthFailure`.
  Future<void> updateProfile({
    required String fullName,
    String? Function()? avatarUrl,
  }) async {
    final me = state;
    if (me == null) throw const SessionEnded();
    final saved = await ref
        .read(profileRepositoryProvider)
        .updateProfile(userId: me.id, fullName: fullName, avatarUrl: avatarUrl);
    if (!ref.mounted || state?.id != me.id) return;
    _version++;
    _profile = saved;
    state = _withProfile(state);
    ref.invalidate(profileProvider(me.id));
  }

  /// "Çıkış Yap": signs out on the backend. If that fails (e.g. offline)
  /// the failure is logged and the user is still signed out here, so the
  /// router goes to login; Supabase has already removed its local session
  /// before the failing server call.
  Future<void> signOut() async {
    try {
      await ref.read(authRepositoryProvider).signOut();
    } catch (error, stack) {
      AppLogger.error('AUTH', 'auth.signOut', error, stack);
    } finally {
      if (ref.mounted) state = null;
    }
  }
}

/// False until the saved session has been restored at app start; the
/// router shows the splash until then.
final authReadyProvider = NotifierProvider<AuthReadyNotifier, bool>(
  AuthReadyNotifier.new,
);

class AuthReadyNotifier extends Notifier<bool> {
  @override
  bool build() {
    final repository = ref.watch(authRepositoryProvider);
    // Always called: Supabase also checks the restored user on the server.
    repository.restoreSession().whenComplete(() {
      if (ref.mounted) state = true;
    });
    return repository.isRestored;
  }
}

/// True after the session ended on its own (expired, user deleted) until
/// the next sign-in: the login screen says so once.
final sessionExpiredProvider = NotifierProvider<SessionExpiredNotifier, bool>(
  SessionExpiredNotifier.new,
);

class SessionExpiredNotifier extends Notifier<bool> {
  @override
  bool build() {
    final subscription = ref
        .watch(authRepositoryProvider)
        .sessionEnded()
        .listen((_) => state = true);
    ref.onDispose(subscription.cancel);
    ref.listen(currentUserProvider, (_, user) {
      if (user != null) state = false;
    });
    return false;
  }
}

/// Latency of a profile save in fake mode; tests set it to zero.
final fakeProfileDelayProvider = Provider<Duration>(
  (ref) => const Duration(milliseconds: 500),
);

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ref.watch(appConfigProvider).isSupabase
      ? SupabaseProfileRepository(Supabase.instance.client)
      : FakeProfileRepository(
          ref.watch(fakeUserStoreProvider),
          delay: ref.watch(fakeProfileDelayProvider),
        ),
);

/// A user's profile, or null if it isn't visible.
final profileProvider = FutureProvider.autoDispose.family<AppUser?, String>(
  (ref, userId) => ref.watch(profileRepositoryProvider).getProfile(userId),
);
