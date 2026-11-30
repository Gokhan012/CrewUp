import '../domain/app_user.dart';
import 'fake_auth_seed.dart';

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

  FakeAccount? accountById(String id) {
    for (final account in _accounts) {
      if (account.user.id == id) return account;
    }
    return null;
  }

  void update(FakeAccount account) {
    final i = _accounts.indexWhere((a) => a.user.id == account.user.id);
    if (i >= 0) _accounts[i] = account;
  }

  List<AppUser> get users => [for (final a in _accounts) a.user];

  AppUser? byId(String id) => accountById(id)?.user;
}
