import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_repository.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_seed.dart';
import 'package:etkinlik_organizatoru/features/auth/data/session_store.dart';
import 'package:etkinlik_organizatoru/features/auth/data/supabase_auth_mapping.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

FakeAuthRepository _auth(SessionStore? sessions) =>
    FakeAuthRepository(delay: Duration.zero, sessions: sessions);

void main() {
  group('fake mode', () {
    test('restores the remembered seeded user', () async {
      final auth = _auth(InMemorySessionStore('user-1'));
      expect(auth.isRestored, isFalse);
      expect(auth.currentUser, isNull);
      final emitted = auth.authStateChanges().first;

      await auth.restoreSession();

      expect(auth.isRestored, isTrue);
      expect(auth.currentUser?.email, 'ece@ornek.com');
      expect((await emitted)?.id, 'user-1');
    });

    test('an unknown remembered id is forgotten; nobody signs in', () async {
      // E.g. a user who signed up in an earlier run (fake data is in memory).
      final sessions = InMemorySessionStore('new-user-1');
      final auth = _auth(sessions);

      await auth.restoreSession();

      expect(auth.isRestored, isTrue);
      expect(auth.currentUser, isNull);
      expect(sessions.userId, isNull);
    });

    test('nothing remembered: restored, signed out', () async {
      final auth = _auth(InMemorySessionStore());
      await auth.restoreSession();
      expect(auth.isRestored, isTrue);
      expect(auth.currentUser, isNull);
    });

    test('without a store it is restored at once (tests)', () {
      expect(_auth(null).isRestored, isTrue);
    });

    test('sign-in stores only the id; sign-out clears it', () async {
      final sessions = InMemorySessionStore();
      final auth = _auth(sessions);
      await auth.restoreSession();

      await auth.signIn(email: 'mert@ornek.com', password: fakeSeedPassword);
      expect(sessions.userId, 'user-2');

      // The debug user switcher signs in as another user.
      await auth.signIn(email: 'ece@ornek.com', password: fakeSeedPassword);
      expect(sessions.userId, 'user-1');

      await auth.signOut();
      expect(sessions.userId, isNull);
      expect(auth.currentUser, isNull);
    });

    test('a sign-in during the restore wins', () async {
      final sessions = InMemorySessionStore('user-2');
      final auth = _auth(sessions);
      final restoring = auth.restoreSession();
      await auth.signIn(email: 'ece@ornek.com', password: fakeSeedPassword);
      await restoring;
      expect(auth.currentUser?.id, 'user-1');
    });

    test('an expired session signs out, forgets and reports it', () async {
      final sessions = InMemorySessionStore();
      final auth = _auth(sessions);
      await auth.signIn(email: 'ece@ornek.com', password: fakeSeedPassword);
      final ended = auth.sessionEnded().first;

      await auth.expireSession();

      await ended;
      expect(auth.currentUser, isNull);
      expect(sessions.userId, isNull);
    });
  });

  group('Supabase mapping', () {
    test('only a rejected or unusable session counts as ended', () {
      expect(
        isInvoluntarySignOut(
          AuthChangeEvent.signedOut,
          SignOutReason.sessionExpired,
        ),
        isTrue,
      );
      expect(
        isInvoluntarySignOut(
          AuthChangeEvent.signedOut,
          SignOutReason.sessionMissing,
        ),
        isTrue,
      );
      expect(
        isInvoluntarySignOut(
          AuthChangeEvent.signedOut,
          SignOutReason.userInitiated,
        ),
        isFalse,
      );
      expect(
        isInvoluntarySignOut(AuthChangeEvent.tokenRefreshed, null),
        isFalse,
      );
    });

    test('a deleted user is a rejection; offline is not', () {
      expect(
        isSessionRejected(
          const AuthException('User not found', statusCode: '404'),
        ),
        isTrue,
      );
      expect(
        isSessionRejected(const AuthException('bad jwt', statusCode: '401')),
        isTrue,
      );
      expect(isSessionRejected(AuthRetryableFetchException()), isFalse);
      expect(
        isSessionRejected(const AuthException('server', statusCode: '500')),
        isFalse,
      );
      expect(isSessionRejected(Exception('socket')), isFalse);
    });
  });
}
