import 'dart:convert';
import 'dart:io';

import 'package:aws_common/aws_common.dart';
import 'package:aws_signature_v4/aws_signature_v4.dart';
import 'package:http/http.dart' as http;
import 'package:rrb_course_app/core/config/env.dart';

/// Reports upload progress as a fraction between 0.0 and 1.0.
typedef ProgressCallback = void Function(double progress);

/// Uploads files to AWS S3.
///
/// Auth model: the app is anonymous to AWS — it exchanges the configured
/// **Cognito Identity Pool** for short-lived AWS credentials (no long-term
/// secret is shipped in the app), then signs each S3 `PutObject` with SigV4.
/// Uploaded objects are public-read, so the returned `https://…s3…/key` URL can
/// be loaded directly by the app (PDF viewer, video player, image) and stored
/// in Firestore — exactly like the old Cloudinary URLs.
class StorageService {
  // Cached Cognito credentials (refreshed shortly before they expire).
  AWSCredentials? _credentials;
  DateTime? _credentialsExpiry;

  String get _region => Env.awsRegion;
  String get _bucket => Env.awsS3Bucket;
  String get _identityPoolId => Env.awsCognitoIdentityPoolId;

  // ── Public API (same signatures the rest of the app already calls) ─────────

  Future<String> uploadProfileImage(String userId, File file) {
    final ext = _extension(file.path, fallback: 'jpg');
    final key = 'profiles/$userId/${_timestamp()}.$ext';
    return _uploadToS3(
      key: key,
      file: file,
      contentType: _contentTypeFor(ext),
      label: 'profile image',
    );
  }

  Future<String> uploadPdf(String materialId, File file,
      {ProgressCallback? onProgress}) {
    final name = _fileName(file.path, fallback: 'document.pdf');
    final key = 'course_pdfs/$materialId/$name';
    return _uploadToS3(
      key: key,
      file: file,
      contentType: 'application/pdf',
      label: 'PDF',
      onProgress: onProgress,
    );
  }

  Future<String> uploadVideo(String courseId, File file,
      {ProgressCallback? onProgress}) {
    final name = _fileName(file.path, fallback: 'video.mp4');
    final ext = _extension(file.path, fallback: 'mp4');
    final key = 'course_videos/$courseId/$name';
    return _uploadToS3(
      key: key,
      file: file,
      contentType: _contentTypeFor(ext),
      label: 'video',
      onProgress: onProgress,
    );
  }

  /// Deletes a profile image previously returned by [uploadProfileImage].
  ///
  /// Requires `s3:DeleteObject` on `profiles/*` for the Cognito role. Returns
  /// `false` instead of throwing when the object can't be removed (wrong host,
  /// missing permission, network error) so that account deletion is never
  /// blocked by a storage failure — the caller decides how to report it.
  Future<bool> deleteProfileImage(String imageUrl) async {
    final key = _profileKeyFromUrl(imageUrl);
    if (key == null) return false;

    try {
      final credentials = await _getCredentials();
      final signer = AWSSigV4Signer(
        credentialsProvider: AWSCredentialsProvider(credentials),
      );
      final scope = AWSCredentialScope(region: _region, service: AWSService.s3);
      final uri = Uri.parse('https://$_bucket.s3.$_region.amazonaws.com/$key');

      final signed = await signer.sign(
        AWSHttpRequest.delete(uri),
        credentialScope: scope,
        serviceConfiguration: S3ServiceConfiguration(),
      );
      final response = await signed.send().response;

      // S3 returns 204 on delete; 404 means it is already gone, which is the
      // outcome we wanted either way.
      final ok = response.statusCode == 204 ||
          response.statusCode == 200 ||
          response.statusCode == 404;
      _log(ok
          ? '[delete] profile image removed: $key'
          : '[delete] profile image FAILED (${response.statusCode}): $key');
      return ok;
    } catch (e) {
      _log('[delete] profile image ERROR: $e');
      return false;
    }
  }

  /// Extracts the S3 object key from one of our own profile-image URLs.
  ///
  /// Returns null for anything we did not upload — notably the Google account
  /// photo URL that Google Sign-In supplies, which must never be touched.
  String? _profileKeyFromUrl(String imageUrl) {
    if (_bucket.isEmpty || _region.isEmpty) return null;
    final uri = Uri.tryParse(imageUrl);
    if (uri == null || !uri.host.startsWith('$_bucket.s3.')) return null;
    final key = uri.path.startsWith('/') ? uri.path.substring(1) : uri.path;
    return key.startsWith('profiles/') ? key : null;
  }

  // ── Cognito Identity Pool → temporary AWS credentials ──────────────────────

  Future<AWSCredentials> _getCredentials() async {
    final now = DateTime.now();
    final cached = _credentials;
    final expiry = _credentialsExpiry;
    if (cached != null &&
        expiry != null &&
        now.isBefore(expiry.subtract(const Duration(minutes: 5)))) {
      return cached;
    }

    if (_region.isEmpty || _identityPoolId.isEmpty) {
      throw Exception(
          'AWS not configured: set AWS_REGION and AWS_COGNITO_IDENTITY_POOL_ID in .env');
    }

    final endpoint = Uri.parse('https://cognito-identity.$_region.amazonaws.com/');

    // 1) GetId — obtain (or reuse) an identity for this anonymous client.
    final idResp = await http.post(
      endpoint,
      headers: const {
        'Content-Type': 'application/x-amz-json-1.1',
        'X-Amz-Target': 'AWSCognitoIdentityService.GetId',
      },
      body: jsonEncode({'IdentityPoolId': _identityPoolId}),
    );
    if (idResp.statusCode != 200) {
      throw Exception('Cognito GetId failed: ${idResp.statusCode} ${idResp.body}');
    }
    final identityId = (jsonDecode(idResp.body) as Map)['IdentityId'] as String;

    // 2) GetCredentialsForIdentity — short-lived AWS creds for that identity.
    final credResp = await http.post(
      endpoint,
      headers: const {
        'Content-Type': 'application/x-amz-json-1.1',
        'X-Amz-Target': 'AWSCognitoIdentityService.GetCredentialsForIdentity',
      },
      body: jsonEncode({'IdentityId': identityId}),
    );
    if (credResp.statusCode != 200) {
      throw Exception(
          'Cognito GetCredentialsForIdentity failed: ${credResp.statusCode} ${credResp.body}');
    }
    final creds =
        (jsonDecode(credResp.body) as Map)['Credentials'] as Map<String, dynamic>;

    _credentials = AWSCredentials(
      creds['AccessKeyId'] as String,
      creds['SecretKey'] as String,
      creds['SessionToken'] as String,
    );
    final exp = creds['Expiration'];
    _credentialsExpiry = exp is num
        ? DateTime.fromMillisecondsSinceEpoch((exp * 1000).round())
        : now.add(const Duration(minutes: 50));
    return _credentials!;
  }

  // ── Signed S3 PutObject (streamed, with progress) ──────────────────────────

  Future<String> _uploadToS3({
    required String key,
    required File file,
    required String contentType,
    required String label,
    ProgressCallback? onProgress,
  }) async {
    if (_bucket.isEmpty || _region.isEmpty) {
      throw Exception('AWS not configured: set AWS_S3_BUCKET and AWS_REGION in .env');
    }

    final credentials = await _getCredentials();
    final total = await file.length();
    final sizeMb = (total / (1024 * 1024)).toStringAsFixed(2);
    _log('[upload] $label start: key=$key size=${sizeMb}MB bucket=$_bucket');

    final signer = AWSSigV4Signer(
      credentialsProvider: AWSCredentialsProvider(credentials),
    );
    final scope = AWSCredentialScope(region: _region, service: AWSService.s3);

    final uri = Uri.parse('https://$_bucket.s3.$_region.amazonaws.com/$key');

    final request = AWSStreamedHttpRequest.put(
      uri,
      headers: {
        AWSHeaders.contentType: contentType,
        AWSHeaders.contentLength: total.toString(),
      },
      body: file.openRead(),
    );

    try {
      final signed = await signer.sign(
        request,
        credentialScope: scope,
        // S3 config: unsigned payload so we can stream large files.
        serviceConfiguration: S3ServiceConfiguration(),
      );

      final operation = signed.send();
      if (onProgress != null && total > 0) {
        operation.requestProgress.listen((sent) {
          onProgress((sent / total).clamp(0.0, 1.0));
        });
      }

      final response = await operation.response;
      if (response.statusCode == 200) {
        _log('[upload] $label success: $uri');
        return uri.toString();
      }
      final body = await response.decodeBody();
      _log('[upload] $label FAILED: status=${response.statusCode} body=$body');
      throw Exception('S3 $label upload failed (${response.statusCode})');
    } catch (e) {
      _log('[upload] $label ERROR: $e');
      rethrow;
    }
  }

  // ── helpers ────────────────────────────────────────────────────────────────

  int _timestamp() => DateTime.now().millisecondsSinceEpoch;

  String _fileName(String path, {required String fallback}) {
    final segment = path.split(RegExp(r'[\\/]')).last;
    return segment.isEmpty ? fallback : segment;
  }

  String _extension(String path, {required String fallback}) {
    final name = _fileName(path, fallback: '');
    final dot = name.lastIndexOf('.');
    if (dot <= 0 || dot == name.length - 1) return fallback;
    return name.substring(dot + 1).toLowerCase();
  }

  String _contentTypeFor(String ext) {
    switch (ext) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      case 'pdf':
        return 'application/pdf';
      case 'mp4':
        return 'video/mp4';
      case 'mov':
        return 'video/quicktime';
      case 'mkv':
        return 'video/x-matroska';
      case 'webm':
        return 'video/webm';
      default:
        return 'application/octet-stream';
    }
  }

  void _log(String message) {
    // ignore: avoid_print
    print(message);
  }
}
