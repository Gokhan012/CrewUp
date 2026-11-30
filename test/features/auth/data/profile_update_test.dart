import 'dart:async';
import 'dart:io';

import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_repository.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_seed.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_user_store.dart';
import 'package:etkinlik_organizatoru/features/auth/data/profile_repository.dart';
import 'package:etkinlik_organizatoru/features/auth/data/supabase_auth_mapping.dart';
import 'package:etkinlik_organizatoru/features/auth/domain/app_user.dart';
import 'package:etkinlik_organizatoru/features/auth/domain/auth_failure.dart';
import 'package:etkinlik_organizatoru/features/auth/presentation/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Like the `profiles` table next to Supabase Auth: rows of its own.
class _SlowProfiles implements ProfileRepository {
  _SlowProfiles(this.row);

  AppUser row;
  Completer<void>? gate;

  @override
  Future<AppUser?> getProfile(String userId) async {
    final found = row;
    await gate?.future;
    return found.id == userId ? found : null;
  }

  @override
  Future<AppUser> updateProfile({
    required String userId,
    required String fullName,
    String? Function()? avatarUrl,
  }) async => row = row.copyWith(fullName: fullName.trim());
}

Future<void> _idle() => Future<void>.delayed(const Duration(milliseconds: 5));

void main() {
  late FakeUserStore store;
  late FakeAuthRepository auth;

  setUp(() {
    store = FakeUserStore();
    auth = FakeAuthRepository(delay: Duration.zero, store: store);
  });

  Future<AppUser> signIn([String password = fakeSeedPassword]) =>
      auth.signIn(email: 'ece@ornek.com', password: password);

  group('fake updateProfile', () {
    late FakeProfileRepository profiles;

    setUp(() => profiles = FakeProfileRepository(store));

    test('saves the trimmed name and keeps the rest', () async {
      final saved = await profiles.updateProfile(
        userId: 'user-1',
        fullName: '  Ece Işık ',
      );
      expect(saved.fullName, 'Ece Işık');
      expect(saved.email, 'ece@ornek.com');
      expect(await profiles.getProfile('user-1'), saved);
      // The password is untouched and sign-in gives the new name.
      expect((await signIn()).fullName, 'Ece Işık');
    });

    test('sets, keeps and removes the photo', () async {
      Future<String?> save(String? Function()? avatarUrl) async =>
          (await profiles.updateProfile(
            userId: 'user-1',
            fullName: 'Ece',
            avatarUrl: avatarUrl,
          )).avatarUrl;
      expect(await save(() => '/a.jpg'), '/a.jpg');
      expect(await save(null), '/a.jpg');
      expect(await save(() => null), isNull);
    });

    test('refuses a bad name and an unknown user', () async {
      for (final name in ['  ', 'a' * 101]) {
        await expectLater(
          profiles.updateProfile(userId: 'user-1', fullName: name),
          throwsA(isA<InvalidFullName>()),
        );
      }
      await expectLater(
        profiles.updateProfile(userId: 'nobody', fullName: 'Ece'),
        throwsA(isA<SessionEnded>()),
      );
    });

    test('the signed-in user of the auth fake follows', () async {
      await signIn();
      await profiles.updateProfile(userId: 'user-1', fullName: 'Ece Işık');
      expect(auth.currentUser?.fullName, 'Ece Işık');
    });
  });

  group('fake changePassword', () {
    test('the new password works, the old one fails', () async {
      await signIn();
      await auth.changePassword('Yeni12345');
      await auth.signOut();
      await expectLater(signIn(), throwsA(isA<InvalidCredentials>()));
      expect((await signIn('Yeni12345')).id, 'user-1');
    });

    test('weak and unchanged passwords are refused', () async {
      await signIn();
      await expectLater(
        auth.changePassword('kisa'),
        throwsA(isA<WeakPassword>()),
      );
      await expectLater(
        auth.changePassword(fakeSeedPassword),
        throwsA(isA<SamePassword>()),
      );
    });

    test('without a session: the session-ended flow', () async {
      final ended = expectLater(auth.sessionEnded(), emits(anything));
      await expectLater(
        auth.changePassword('Yeni12345'),
        throwsA(isA<SessionEnded>()),
      );
      await ended;
    });
  });

  group('Supabase mapping', () {
    test('the update sends only the trimmed name', () {
      expect(profileUpdateRow(fullName: ' Şule Işık '), {
        'full_name': 'Şule Işık',
      });
    });

    test('profile errors', () {
      AuthFailure map(String code) =>
          mapProfileError(PostgrestException(message: 'x', code: code));
      expect(map('23514'), isA<InvalidFullName>());
      expect(map('22001'), isA<InvalidFullName>());
      expect(map('PGRST301'), isA<SessionEnded>());
      expect(map('PGRST303'), isA<SessionEnded>());
      expect(map('42501'), isA<UnknownAuthFailure>());
      expect(
        mapProfileError(const SocketException('x')),
        isA<NetworkFailure>(),
      );
      expect(mapProfileError(const SessionEnded()), isA<SessionEnded>());
    });

    test('password errors', () {
      expect(
        mapAuthError(
          const AuthApiException('x', statusCode: '422', code: 'same_password'),
        ),
        isA<SamePassword>(),
      );
      expect(
        mapAuthError(
          AuthWeakPasswordException(
            message: 'x',
            statusCode: '422',
            reasons: const [],
          ),
        ),
        isA<WeakPassword>(),
      );
      expect(mapAuthError(AuthSessionMissingException()), isA<SessionEnded>());
    });

    test('which errors mean the session is gone', () {
      expect(isSessionGone(AuthSessionMissingException()), isTrue);
      expect(
        isSessionGone(
          const AuthApiException(
            'x',
            statusCode: '403',
            code: 'session_not_found',
          ),
        ),
        isTrue,
      );
      expect(
        isSessionGone(
          const AuthApiException('x', statusCode: '422', code: 'same_password'),
        ),
        isFalse,
      );
      expect(isSessionGone(AuthRetryableFetchException()), isFalse);
    });
  });

  // Supabase keeps the sign-up name in the auth session; the profile row
  // holds the edited one.
  group('currentUserProvider', () {
    late _SlowProfiles profiles;

    setUp(() {
      profiles = _SlowProfiles(
        const AppUser(id: 'user-1', fullName: 'Ece Yeni', email: ''),
      );
    });

    ProviderContainer container() {
      final c = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          profileRepositoryProvider.overrideWithValue(profiles),
        ],
      );
      addTearDown(c.dispose);
      c.listen(currentUserProvider, (_, _) {});
      return c;
    }

    test('the profile name wins at start and after sign-in', () async {
      await signIn();
      final c = container();
      await _idle();
      expect(c.read(currentUserProvider)?.fullName, 'Ece Yeni');
      expect(c.read(currentUserProvider)?.email, 'ece@ornek.com');

      await c.read(currentUserProvider.notifier).signOut();
      expect(c.read(currentUserProvider), isNull);
      await signIn();
      await _idle();
      expect(c.read(currentUserProvider)?.fullName, 'Ece Yeni');
    });

    test('a saved name stays, also against an older load', () async {
      await signIn();
      profiles.gate = Completer<void>();
      final c = container();
      await c
          .read(currentUserProvider.notifier)
          .updateProfile(fullName: 'Ece Son');
      expect(c.read(currentUserProvider)?.fullName, 'Ece Son');
      profiles.gate!.complete();
      await _idle();
      expect(c.read(currentUserProvider)?.fullName, 'Ece Son');
    });

    test("another user never gets the previous one's name", () async {
      await signIn();
      final c = container();
      await _idle();
      await auth.signIn(email: 'mert@ornek.com', password: fakeSeedPassword);
      await _idle();
      expect(c.read(currentUserProvider)?.fullName, 'Mert Kaya');
    });

    test('the profile shown elsewhere is reloaded', () async {
      await signIn();
      final c = container();
      c.listen(profileProvider('user-1'), (_, _) {});
      await _idle();
      await c
          .read(currentUserProvider.notifier)
          .updateProfile(fullName: 'Ece Son');
      await _idle();
      expect(c.read(profileProvider('user-1')).value?.fullName, 'Ece Son');
    });
  });
}
