import 'package:firebase_messaging/firebase_messaging.dart';

/// FCM: subscribe users to topic "all_users" for admin broadcast.
/// Sending from admin app requires a Cloud Function that triggers on
/// a Firestore document (e.g. notification_requests) and sends to topic.
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {}

class FCMService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  Future<void> init() async {
    await _messaging.requestPermission();
    await _messaging.subscribeToTopic('all_users');
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  }

  Future<String?> getToken() async {
    return _messaging.getToken();
  }
}
