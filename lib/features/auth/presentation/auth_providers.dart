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
import '../domain/password_recovery.dart';

final fakeUserStoreProvider = Provider<FakeUserStore>((ref) => FakeUserStore());

final sessionStoreProvider = Provider<SessionStore>(
  (ref) => SharedPreferencesSessionStore(),
);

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

final currentUserProvider = NotifierProvider<CurrentUserNotifier, AppUser?>(
  CurrentUserNotifier.new,
);

class CurrentUserNotifier extends Notifier<AppUser?> {
  AppUser? _profile;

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
      AppLogger.error('PROFILE', 'profile.load', error, stack);
    }
  }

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

final authReadyProvider = NotifierProvider<AuthReadyNotifier, bool>(
  AuthReadyNotifier.new,
);

class AuthReadyNotifier extends Notifier<bool> {
  @override
  bool build() {
    final repository = ref.watch(authRepositoryProvider);
    repository.restoreSession().whenComplete(() {
      if (ref.mounted) state = true;
    });
    return repository.isRestored;
  }
}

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

enum PasswordRecoveryStatus { none, active, linkFailed }

final passwordRecoveryProvider =
    NotifierProvider<PasswordRecoveryNotifier, PasswordRecoveryStatus>(
      PasswordRecoveryNotifier.new,
    );

class PasswordRecoveryNotifier extends Notifier<PasswordRecoveryStatus> {
  @override
  PasswordRecoveryStatus build() {
    final subscription = ref
        .watch(authRepositoryProvider)
        .passwordRecovery()
        .listen(_onEvent);
    ref.onDispose(subscription.cancel);
    ref.listen(currentUserProvider.select((u) => u?.id), (_, id) {
      final stale = id == null
          ? PasswordRecoveryStatus.active
          : PasswordRecoveryStatus.linkFailed;
      if (state == stale) done();
    });
    return PasswordRecoveryStatus.none;
  }

  void _onEvent(PasswordRecoveryEvent event) {
    switch (event) {
      case PasswordRecoveryEvent.started:
        state = PasswordRecoveryStatus.active;
      case PasswordRecoveryEvent.linkFailed:
        if (ref.read(currentUserProvider) == null) {
          state = PasswordRecoveryStatus.linkFailed;
        }
    }
  }

  void done() => state = PasswordRecoveryStatus.none;
}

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

final profileProvider = FutureProvider.autoDispose.family<AppUser?, String>(
  (ref, userId) => ref.watch(profileRepositoryProvider).getProfile(userId),
);
