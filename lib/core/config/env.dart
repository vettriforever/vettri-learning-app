import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Centralised, type-safe access to runtime configuration loaded from the
/// `.env` asset.
///
/// Call [Env.load] exactly once during app start-up (in `main`) before any
/// value is read. Each getter falls back to a sensible default so the app
/// still runs if a key is missing from `.env`.
class Env {
  const Env._();

  /// Loads the `.env` asset. Never throws — if the file is absent the getters
  /// simply return their fallbacks.
  static Future<void> load() async {
    try {
      await dotenv.load(fileName: '.env');
    } catch (_) {
      // Missing/!malformed .env — fall back to defaults below.
    }
  }

  static String _get(String key, {String fallback = ''}) =>
      dotenv.maybeGet(key)?.trim().isNotEmpty == true
          ? dotenv.maybeGet(key)!.trim()
          : fallback;

  // ── Razorpay ──────────────────────────────────────────────────────────────
  static String get razorpayKeyId =>
      _get('RAZORPAY_KEY_ID', fallback: 'rzp_test_SNvG18dqkDce77');

  // ── AWS S3 (uploads via Cognito Identity Pool temp credentials) ─────────────
  /// AWS region of the S3 bucket + Cognito pool, e.g. `ap-south-1`.
  static String get awsRegion => _get('AWS_REGION');

  /// Target S3 bucket name (objects are stored public-read so the app can load
  /// the returned URLs directly).
  static String get awsS3Bucket => _get('AWS_S3_BUCKET');

  /// Cognito Identity Pool id, e.g. `ap-south-1:xxxx-xxxx-xxxx`. Its
  /// unauthenticated role must grant `s3:PutObject` on the bucket.
  static String get awsCognitoIdentityPoolId =>
      _get('AWS_COGNITO_IDENTITY_POOL_ID');
}
