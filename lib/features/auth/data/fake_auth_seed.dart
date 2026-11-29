import '../domain/app_user.dart';

/// Password of every seeded fake account. Lives only here.
const fakeSeedPassword = 'Test1234';

class FakeAccount {
  const FakeAccount(this.user, this.password);

  final AppUser user;
  final String password;
}

const fakeSeedAccounts = [
  FakeAccount(
    AppUser(id: 'user-1', fullName: 'Ece Yıldız', email: 'ece@ornek.com'),
    fakeSeedPassword,
  ),
  FakeAccount(
    AppUser(id: 'user-2', fullName: 'Mert Kaya', email: 'mert@ornek.com'),
    fakeSeedPassword,
  ),
  FakeAccount(
    AppUser(id: 'user-3', fullName: 'Selin Aydın', email: 'selin@ornek.com'),
    fakeSeedPassword,
  ),
  FakeAccount(
    AppUser(id: 'user-4', fullName: 'Berk Şahin', email: 'berk@ornek.com'),
    fakeSeedPassword,
  ),
];

/// More people for the friends demo (friends of friends, suggestions,
/// search). Not in the debug user switcher; same password.
const fakeExtraAccounts = [
  FakeAccount(
    AppUser(id: 'user-5', fullName: 'Zeynep Kaya', email: 'zeynep@ornek.com'),
    fakeSeedPassword,
  ),
  FakeAccount(
    AppUser(id: 'user-6', fullName: 'Emre Yılmaz', email: 'emre@ornek.com'),
    fakeSeedPassword,
  ),
  FakeAccount(
    AppUser(id: 'user-7', fullName: 'Elif Demir', email: 'elif@ornek.com'),
    fakeSeedPassword,
  ),
  FakeAccount(
    AppUser(id: 'user-8', fullName: 'Can Arslan', email: 'can@ornek.com'),
    fakeSeedPassword,
  ),
  FakeAccount(
    AppUser(id: 'user-9', fullName: 'Deniz Çelik', email: 'deniz@ornek.com'),
    fakeSeedPassword,
  ),
  FakeAccount(
    AppUser(id: 'user-10', fullName: 'Ayşe Koç', email: 'ayse@ornek.com'),
    fakeSeedPassword,
  ),
];

/// Everyone in the fake user store by default.
const fakeAllAccounts = [...fakeSeedAccounts, ...fakeExtraAccounts];
