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
  // Network / DNS failures (flaky connection): surface a clear, actionable
  // message instead of a generic "authentication failed".
  final lower = msg.toLowerCase();
  if (lower.contains('network') ||
      lower.contains('unable to resolve host') ||
      lower.contains('unknownhost') ||
      lower.contains('failed host lookup') ||
      lower.contains('connection') ||
      lower.contains('timed out') ||
      lower.contains('timeout')) {
    return 'Network error. Check your connection and try again.';
  }
  // String fallbacks for when the reCAPTCHA wrapper strips the error code and
  // only the message survives.
  if (lower.contains('already in use')) {
    return 'Email already in use. Try signing in instead.';
  }
  if (lower.contains('password is invalid') ||
      lower.contains('no user record') ||
      lower.contains('invalid-credential') ||
      lower.contains('incorrect')) {
    return 'Invalid email or password. Please try again.';
  }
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
