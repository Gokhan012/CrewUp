import '../domain/app_user.dart';
import 'fake_auth_seed.dart';

/// In-memory accounts shared by the fake auth, profile and event
/// repositories (like the `auth.users` / `profiles` tables of the backend).
class FakeUserStore {
  FakeUserStore([List<FakeAccount> accounts = fakeAllAccounts])
    : _accounts = [...accounts];

  final List<FakeAccount> _accounts;

  void add(FakeAccount account) => _accounts.add(account);

  FakeAccount? byEmail(String normalizedEmail) {
    for (final account in _accounts) {
      if (account.user.email == normalizedEmail) return account;
    }
    return null;
  }

  /// Every account's user, in store order.
  List<AppUser> get users => [for (final a in _accounts) a.user];

  AppUser? byId(String id) {
    for (final account in _accounts) {
      if (account.user.id == id) return account.user;
    }
    return null;
  }
}
