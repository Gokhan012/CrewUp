import '../domain/app_user.dart';
import '../domain/auth_failure.dart';
import '../../profile/domain/profile_name.dart';
import 'fake_auth_seed.dart';
import 'fake_user_store.dart';

abstract interface class ProfileRepository {
  Future<AppUser?> getProfile(String userId);

  Future<AppUser> updateProfile({
    required String userId,
    required String fullName,
    String? Function()? avatarUrl,
  });
}

class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository(this._store, {this.delay = Duration.zero});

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
