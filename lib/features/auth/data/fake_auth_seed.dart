import '../domain/app_user.dart';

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

const fakeAllAccounts = [...fakeSeedAccounts, ...fakeExtraAccounts];
