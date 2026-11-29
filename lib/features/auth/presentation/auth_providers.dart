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
final currentUserProvider = NotifierProvider<CurrentUserNotifier, AppUser?>(
  CurrentUserNotifier.new,
);

class CurrentUserNotifier extends Notifier<AppUser?> {
  @override
  AppUser? build() {
    final repository = ref.watch(authRepositoryProvider);
    final subscription = repository.authStateChanges().listen(
      (user) => state = user,
    );
    ref.onDispose(subscription.cancel);
    return repository.currentUser;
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

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ref.watch(appConfigProvider).isSupabase
      ? SupabaseProfileRepository(Supabase.instance.client)
      : FakeProfileRepository(ref.watch(fakeUserStoreProvider)),
);

/// A user's profile, or null if it isn't visible.
final profileProvider = FutureProvider.autoDispose.family<AppUser?, String>(
  (ref, userId) => ref.watch(profileRepositoryProvider).getProfile(userId),
);
