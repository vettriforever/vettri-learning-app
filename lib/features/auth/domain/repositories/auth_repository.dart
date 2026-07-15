import '../models/user_model.dart';

/// Thrown when Firebase refuses a sensitive operation (such as deleting the
/// account) because the sign-in is too old, or when a required re-auth flow was
/// cancelled by the user.
class ReauthRequiredException implements Exception {
  @override
  String toString() => 'Please sign in again to continue.';
}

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

  /// Provider ids linked to the signed-in account, e.g. `password`,
  /// `google.com`. Empty when signed out. Used to pick a re-auth flow.
  List<String> get signInProviders;

  /// Re-authenticates an email/password account.
  Future<void> reauthenticateWithPassword(String password);

  /// Re-authenticates by running the Google sign-in flow again.
  /// Throws [ReauthRequiredException] if the user cancels.
  Future<void> reauthenticateWithGoogle();

  /// Permanently deletes the signed-in Firebase account.
  ///
  /// Firestore and storage data must be removed *before* calling this, while
  /// the user is still authenticated — the security rules require it.
  /// Throws [ReauthRequiredException] when Firebase wants a fresh sign-in.
  Future<void> deleteAccount();
}
