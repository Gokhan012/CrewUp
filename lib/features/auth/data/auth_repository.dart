import '../domain/app_user.dart';
import '../domain/password_recovery.dart';

abstract interface class AuthRepository {
  AppUser? get currentUser;

  Stream<AppUser?> authStateChanges();

  bool get isRestored;

  Future<void> restoreSession();

  Stream<void> sessionEnded();

  Future<AppUser> signIn({required String email, required String password});

  Future<AppUser> signUp({
    required String fullName,
    required String email,
    required String password,
  });

  Future<void> sendPasswordReset(String email);

  Stream<PasswordRecoveryEvent> passwordRecovery();

  Future<void> resetPassword(String newPassword);

  Future<void> changePassword(String newPassword);

  Future<void> signOut();
}
