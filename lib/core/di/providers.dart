import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rrb_course_app/core/services/account_deletion_service.dart';
import 'package:rrb_course_app/core/services/firestore_service.dart';
import 'package:rrb_course_app/core/services/fcm_service.dart';
import 'package:rrb_course_app/core/services/storage_service.dart';
import 'package:rrb_course_app/core/services/quiz_service.dart';
import 'package:rrb_course_app/features/auth/data/repositories/firebase_auth_repository.dart';
import 'package:rrb_course_app/features/auth/domain/models/user_model.dart';

final firestoreServiceProvider = Provider<FirestoreService>((ref) => FirestoreService());
final storageServiceProvider = Provider<StorageService>((ref) => StorageService());
final fcmServiceProvider = Provider<FCMService>((ref) => FCMService());
final quizServiceProvider = Provider<QuizService>((ref) => QuizService());

final authRepositoryProvider = Provider<FirebaseAuthRepository>((ref) => FirebaseAuthRepository());

final accountDeletionServiceProvider = Provider<AccountDeletionService>((ref) =>
    AccountDeletionService(
      ref.read(firestoreServiceProvider),
      ref.read(storageServiceProvider),
      ref.read(authRepositoryProvider),
    ));

/// Used to force-refresh user data when switching accounts
final userRefreshProvider = StateProvider<int>((ref) => 0);

/// Current user with Firestore profile (role, purchasedCourses). Use this for routing and UI.
final currentUserProvider = StreamProvider<UserModel?>((ref) {
  final auth = FirebaseAuth.instance;
  final firestore = ref.read(firestoreServiceProvider);
  // Watch refresh provider to trigger rebuild on account switch
  ref.watch(userRefreshProvider);

  return auth.authStateChanges().asyncExpand((fbUser) async* {
    if (fbUser == null) {
      yield null;
      return;
    }
    await firestore.createOrUpdateUser(
      uid: fbUser.uid,
      email: fbUser.email ?? '',
      name: fbUser.displayName,
      photoUrl: fbUser.photoURL,
    );
    yield* firestore.streamUserProfile(fbUser.uid);
  });
});
