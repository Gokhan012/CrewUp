import '../domain/app_user.dart';
import '../domain/auth_failure.dart';
import '../../profile/domain/profile_name.dart';
import 'fake_auth_seed.dart';
import 'fake_user_store.dart';

/// User profiles (the `profiles` table).
abstract interface class ProfileRepository {
  /// The profile, or null if it doesn't exist or isn't visible.
  Future<AppUser?> getProfile(String userId);

  /// Changes my own profile and returns it as saved; [fullName] is trimmed.
  /// [avatarUrl] null keeps the photo, a function returning null removes
  /// it. The Supabase profile ignores the photo until there is a storage
  /// bucket (`Capabilities.avatarPhotos`). Throws an [AuthFailure].
  Future<AppUser> updateProfile({
    required String userId,
    required String fullName,
    String? Function()? avatarUrl,
  });
}

class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository(this._store, {this.delay = Duration.zero});

  /// Artificial latency of a save, so its loading state is visible.
  final Duration delay;

  final FakeUserStore _store;

  @override
  Future<AppUser?> getProfile(String userId) async => _store.byId(userId);

  @override
  Future<AppUser> updateProfile({
    required String userId,
    required String fullName,
    String? Function()? avatarUrl,
  }) async {
    await Future<void>.delayed(delay);
    if (ProfileName.validate(fullName) != null) throw const InvalidFullName();
    final account = _store.accountById(userId);
    if (account == null) throw const SessionEnded();
    final user = account.user.copyWith(
      fullName: fullName.trim(),
      avatarUrl: avatarUrl,
    );
    _store.update(FakeAccount(user, account.password));
    return user;
  }
}
