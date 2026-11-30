import '../domain/app_user.dart';
import '../domain/auth_failure.dart';

/// Authentication backend. Every method throws an [AuthFailure] on error.
abstract interface class AuthRepository {
  /// The signed-in user, or null.
  AppUser? get currentUser;

  /// Emits the new user (or null) whenever the auth state changes.
  Stream<AppUser?> authStateChanges();

  /// Whether the session saved by the last run has been restored, so
  /// [currentUser] is the final answer for app start.
  bool get isRestored;

  /// Restores the saved session (if any). Completes, never throws, once
  /// [isRestored]; the router shows the splash until then.
  Future<void> restoreSession();

  /// Emits when the session ended without the user signing out: an
  /// expired or invalid refresh token, or the user deleted on the server.
  /// The user is already signed out locally.
  Stream<void> sessionEnded();

  Future<AppUser> signIn({required String email, required String password});

  /// Creates the account and signs it in.
  Future<AppUser> signUp({
    required String fullName,
    required String email,
    required String password,
  });

  /// Sends a password reset e-mail. Succeeds for unknown addresses too, so
  /// nobody can find out which e-mails are registered.
  Future<void> sendPasswordReset(String email);

  /// Sets a new password for the signed-in user. Throws [WeakPassword],
  /// [SamePassword] or [SessionEnded]; in the last case the user is signed
  /// out locally and [sessionEnded] emits.
  Future<void> changePassword(String newPassword);

  /// Also forgets the saved session.
  Future<void> signOut();
}
