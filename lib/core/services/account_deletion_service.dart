import 'package:rrb_course_app/core/services/firestore_service.dart';
import 'package:rrb_course_app/core/services/storage_service.dart';
import 'package:rrb_course_app/features/auth/data/repositories/firebase_auth_repository.dart';

/// Outcome of an account deletion, so the UI can be honest about what happened
/// rather than claiming a clean sweep.
class AccountDeletionResult {
  /// True when the stored profile photo was removed (or there was none).
  final bool photoRemoved;

  const AccountDeletionResult({required this.photoRemoved});
}

/// Deletes a user's account and the data attached to it.
///
/// Google Play requires an in-app account-deletion path for any app that lets
/// users create an account. What is removed and what is retained is documented
/// at https://vettri-academy-v2.web.app/delete-account — keep the two in step.
class AccountDeletionService {
  final FirestoreService _firestore;
  final StorageService _storage;
  final FirebaseAuthRepository _auth;

  AccountDeletionService(this._firestore, this._storage, this._auth);

  /// Deletes the signed-in user's data, then the account itself.
  ///
  /// Ordering is deliberate: the Firestore rules authorise a user to delete
  /// only their *own* data, so every document must go while the credential is
  /// still valid. Deleting the auth account first would strand the data.
  ///
  /// Throws [ReauthRequiredException] (from the auth layer) when Firebase wants
  /// a fresh sign-in; the caller should re-authenticate and call this again.
  /// Nothing is deleted in that case — `user.delete()` is the last step.
  Future<AccountDeletionResult> deleteCurrentAccount(String uid) async {
    // 1. Profile photo (best-effort — never block deletion on storage).
    final profile = await _firestore.getUserProfile(uid);
    final photoUrl = profile?.photoUrl;
    var photoRemoved = true;
    if (photoUrl != null && photoUrl.isNotEmpty) {
      photoRemoved = await _storage.deleteProfileImage(photoUrl);
    }

    // 2. Firestore data (profile document + mock-test history).
    await _firestore.deleteUserData(uid);

    // 3. The auth account itself, last.
    await _auth.deleteAccount();

    return AccountDeletionResult(photoRemoved: photoRemoved);
  }
}
