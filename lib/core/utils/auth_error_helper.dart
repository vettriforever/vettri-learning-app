import 'package:firebase_auth/firebase_auth.dart';

/// Converts Firebase Auth errors to user-friendly messages.
String authErrorMessage(Object e) {
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Invalid email or password. Please try again.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'network-request-failed':
        return 'Network error. Check your connection.';
      case 'email-already-in-use':
        return 'Email already in use. Try signing in instead.';
      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';
      default:
        return e.message ?? 'Authentication failed. Please try again.';
    }
  }
  final msg = e.toString();
  // Handle known Firebase Auth platform bridge (Pigeon) type cast bug:
  // treat it as a generic failure rather than telling user to reinstall.
  if (msg.contains('PigeonUserDetails') ||
      (msg.contains('List<Object') && msg.contains('type cast'))) {
    return 'Authentication failed. Please try again.';
  }
  return msg
      .replaceFirst('Exception: ', '')
      .replaceFirst('FirebaseAuthException: ', '');
}
