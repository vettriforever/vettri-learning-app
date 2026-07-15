import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:rrb_course_app/features/auth/domain/models/user_model.dart';
import 'package:rrb_course_app/features/auth/domain/repositories/auth_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  UserModel? _userFromFirebase(User? user) {
    if (user == null) return null;
    return UserModel(
      id: user.uid,
      email: user.email ?? '',
      displayName: user.displayName,
      photoUrl: user.photoURL,
    );
  }

  /// Known firebase_auth platform-channel ("Pigeon") bug: certain plugin
  /// versions throw `type 'List<Object?>' is not a subtype of type
  /// 'PigeonUserDetails?'` while *decoding a successful* sign-in/sign-up result.
  /// The auth itself succeeds — `currentUser` is populated — so we treat this
  /// specific error as success instead of surfacing a bogus failure.
  bool _isPigeonTypeCastBug(Object e) {
    final msg = e.toString();
    return msg.contains('PigeonUserDetails') ||
        (msg.contains('List<Object') && msg.contains('type cast')) ||
        (msg.contains('List<Object') && msg.contains('subtype'));
  }

  @override
  Stream<UserModel?> get authStateChanges =>
      _firebaseAuth.authStateChanges().map(_userFromFirebase);

  @override
  UserModel? get currentUser => _userFromFirebase(_firebaseAuth.currentUser);

  @override
  Future<UserModel?> signInWithEmail(String email, String password) async {
    try {
      final credential = await _firebaseAuth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return _userFromFirebase(credential.user);
    } catch (e) {
      // Pigeon bug: sign-in actually succeeded; fall back to the current user.
      if (_isPigeonTypeCastBug(e) && _firebaseAuth.currentUser != null) {
        return _userFromFirebase(_firebaseAuth.currentUser);
      }
      rethrow;
    }
  }

  @override
  Future<UserModel?> signUpWithEmail(String email, String password) async {
    User? user;
    try {
      final credential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      user = credential.user;
    } catch (e) {
      // Pigeon bug: the account was created even though the result failed to
      // decode. Recover the freshly-created user instead of failing signup.
      if (_isPigeonTypeCastBug(e) && _firebaseAuth.currentUser != null) {
        user = _firebaseAuth.currentUser;
      } else {
        rethrow;
      }
    }
    // Kick off the verification email, but never let an email-delivery problem
    // (e.g. a misconfigured SMTP provider) fail the whole signup. The account is
    // already created; the user can resend from the verify screen.
    try {
      await user?.sendEmailVerification();
    } catch (_) {/* ignored — retryable from the verify-email screen */}
    return _userFromFirebase(user);
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    await _firebaseAuth.sendPasswordResetEmail(email: email);
  }

  @override
  bool get isEmailVerified => _firebaseAuth.currentUser?.emailVerified ?? false;

  @override
  Future<void> sendEmailVerification() async {
    final user = _firebaseAuth.currentUser;
    if (user != null && !user.emailVerified) {
      await user.sendEmailVerification();
    }
  }

  @override
  Future<bool> reloadAndCheckEmailVerified() async {
    final user = _firebaseAuth.currentUser;
    if (user == null) return false;
    // reload() can throw the Pigeon type-cast bug even though the native reload
    // succeeds. Swallow that specific error and read the refreshed state below.
    try {
      await user.reload();
    } catch (e) {
      if (!_isPigeonTypeCastBug(e)) rethrow;
    }
    // Force a token refresh too — this reaches the server independently of
    // reload() and updates emailVerified reliably; also Pigeon-guarded.
    try {
      await user.getIdToken(true);
    } catch (e) {
      if (!_isPigeonTypeCastBug(e)) {/* network etc. — state read below */}
    }
    return _firebaseAuth.currentUser?.emailVerified ?? false;
  }

  @override
  Future<UserModel?> signInWithGoogle() async {
    final googleUser = await _googleSignIn.signIn();
    if (googleUser == null) return null;

    final googleAuth = await googleUser.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    try {
      final userCredential = await _firebaseAuth.signInWithCredential(credential);
      return _userFromFirebase(userCredential.user);
    } catch (e) {
      // Pigeon bug: credential sign-in succeeded; fall back to the current user.
      if (_isPigeonTypeCastBug(e) && _firebaseAuth.currentUser != null) {
        return _userFromFirebase(_firebaseAuth.currentUser);
      }
      rethrow;
    }
  }

  @override
  Future<void> signOut() async {
    await Future.wait([
      _firebaseAuth.signOut(),
      _googleSignIn.signOut(),
    ]);
  }

  @override
  List<String> get signInProviders =>
      _firebaseAuth.currentUser?.providerData
          .map((info) => info.providerId)
          .toList() ??
      const [];

  @override
  Future<void> reauthenticateWithPassword(String password) async {
    final user = _firebaseAuth.currentUser;
    final email = user?.email;
    if (user == null || email == null || email.isEmpty) {
      throw ReauthRequiredException();
    }
    final credential =
        EmailAuthProvider.credential(email: email, password: password);
    try {
      await user.reauthenticateWithCredential(credential);
    } catch (e) {
      // Pigeon bug: the re-auth succeeded but decoding the result failed.
      if (!_isPigeonTypeCastBug(e)) rethrow;
    }
  }

  @override
  Future<void> reauthenticateWithGoogle() async {
    final user = _firebaseAuth.currentUser;
    if (user == null) throw ReauthRequiredException();

    // Sign out first so the account chooser always appears — re-auth must be a
    // deliberate act, not a silent one.
    await _googleSignIn.signOut();
    final googleUser = await _googleSignIn.signIn();
    if (googleUser == null) throw ReauthRequiredException(); // cancelled

    final googleAuth = await googleUser.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    try {
      await user.reauthenticateWithCredential(credential);
    } catch (e) {
      if (!_isPigeonTypeCastBug(e)) rethrow;
    }
  }

  @override
  Future<void> deleteAccount() async {
    final user = _firebaseAuth.currentUser;
    if (user == null) return;
    try {
      await user.delete();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') throw ReauthRequiredException();
      rethrow;
    } catch (e) {
      // Pigeon bug: the account was deleted even though decoding failed.
      if (!_isPigeonTypeCastBug(e)) rethrow;
    }
    // Drop the cached Google session too, so the next sign-in starts clean.
    try {
      await _googleSignIn.signOut();
    } catch (_) {/* the account is already gone; nothing to recover */}
  }

  @override
  Future<void> updateProfile({String? displayName, String? photoUrl}) async {
    final user = _firebaseAuth.currentUser;
    if (user == null) return;

    if (displayName != null) {
      await user.updateDisplayName(displayName);
    }
    if (photoUrl != null) {
      await user.updatePhotoURL(photoUrl);
    }
    await user.reload();
  }
}
