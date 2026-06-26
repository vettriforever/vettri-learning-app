import '../models/user_model.dart';

abstract class AuthRepository {
  Stream<UserModel?> get authStateChanges;
  UserModel? get currentUser;

  Future<UserModel?> signInWithEmail(String email, String password);
  Future<UserModel?> signUpWithEmail(String email, String password);

  /// Sends a password-reset email to [email] (no-op if the address has no
  /// email/password account, which Firebase silently ignores).
  Future<void> sendPasswordResetEmail(String email);
  Future<UserModel?> signInWithGoogle();
  Future<void> signOut();
  Future<void> updateProfile({String? displayName, String? photoUrl});

  /// Whether the currently signed-in account has a verified email.
  bool get isEmailVerified;

  /// Sends a verification email to the current user (no-op if already verified).
  Future<void> sendEmailVerification();

  /// Reloads the current user from Firebase and returns the fresh
  /// email-verified status.
  Future<bool> reloadAndCheckEmailVerified();
}
