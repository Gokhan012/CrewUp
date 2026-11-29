import '../domain/app_user.dart';
import 'fake_user_store.dart';

/// Read access to user profiles (the future `profiles` table).
abstract interface class ProfileRepository {
  /// The profile, or null if it doesn't exist or isn't visible.
  Future<AppUser?> getProfile(String userId);
}

class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository(this._store);

  final FakeUserStore _store;

  @override
  Future<AppUser?> getProfile(String userId) async => _store.byId(userId);
}
