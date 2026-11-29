import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_repository.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_seed.dart';
import 'package:etkinlik_organizatoru/features/auth/domain/app_user.dart';
import 'package:etkinlik_organizatoru/features/auth/domain/auth_failure.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeAuthRepository repo;
  final ece = fakeSeedAccounts.first.user;

  setUp(() => repo = FakeAuthRepository(delay: Duration.zero));
  tearDown(() => repo.dispose());

  test('starts signed out with 4 seeded users', () {
    expect(repo.currentUser, isNull);
    expect(fakeSeedAccounts, hasLength(4));
  });

  group('signIn', () {
    test('correct password signs in and emits the user', () async {
      final emitted = <AppUser?>[];
      repo.authStateChanges().listen(emitted.add);

      final user = await repo.signIn(
        email: ece.email,
        password: fakeSeedPassword,
      );

      expect(user, ece);
      expect(repo.currentUser, ece);
      await pumpEventQueue();
      expect(emitted, [ece]);
    });

    test('e-mail is case- and whitespace-insensitive', () async {
      final user = await repo.signIn(
        email: '  ECE@Ornek.com ',
        password: fakeSeedPassword,
      );
      expect(user, ece);
    });

    test('wrong password fails with InvalidCredentials', () async {
      await expectLater(
        repo.signIn(email: ece.email, password: 'yanlis-sifre'),
        throwsA(isA<InvalidCredentials>()),
      );
      expect(repo.currentUser, isNull);
    });

    test('unknown e-mail fails with the same InvalidCredentials', () async {
      await expectLater(
        repo.signIn(email: 'yok@ornek.com', password: fakeSeedPassword),
        throwsA(isA<InvalidCredentials>()),
      );
    });
  });

  group('signUp', () {
    test('new account is created and signed in', () async {
      final user = await repo.signUp(
        fullName: ' Şule Işık ',
        email: 'Sule@Ornek.com',
        password: 'Guclu1234',
      );

      expect(user.fullName, 'Şule Işık');
      expect(user.email, 'sule@ornek.com');
      expect(repo.currentUser, user);

      await repo.signOut();
      expect(
        await repo.signIn(email: 'sule@ornek.com', password: 'Guclu1234'),
        user,
      );
    });

    test('existing e-mail fails with EmailAlreadyUsed', () async {
      await expectLater(
        repo.signUp(
          fullName: 'Başka Ece',
          email: 'ECE@ornek.com',
          password: 'Guclu1234',
        ),
        throwsA(isA<EmailAlreadyUsed>()),
      );
      expect(repo.currentUser, isNull);
    });

    test('short password fails with WeakPassword', () async {
      await expectLater(
        repo.signUp(
          fullName: 'Yeni Kişi',
          email: 'yeni@ornek.com',
          password: '1234567',
        ),
        throwsA(isA<WeakPassword>()),
      );
    });
  });

  test('signOut clears the user and emits null', () async {
    await repo.signIn(email: ece.email, password: fakeSeedPassword);
    final emitted = <AppUser?>[];
    repo.authStateChanges().listen(emitted.add);

    await repo.signOut();

    expect(repo.currentUser, isNull);
    await pumpEventQueue();
    expect(emitted, [null]);
  });

  test('sendPasswordReset succeeds for known and unknown e-mails', () async {
    await repo.sendPasswordReset(ece.email);
    await repo.sendPasswordReset('yok@ornek.com');
  });
}
