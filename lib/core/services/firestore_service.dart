import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:rrb_course_app/core/models/course_model.dart';
import 'package:rrb_course_app/core/models/purchase_model.dart';
import 'package:rrb_course_app/features/auth/domain/models/user_model.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ——— Users ———
  static const _users = 'users';
  static const _courses = 'courses';
  static const _purchases = 'purchases';

  Future<UserModel?> getUserProfile(String uid) async {
    final doc = await _firestore.collection(_users).doc(uid).get();
    if (doc.data() == null) return null;
    return _userFromMap(uid, doc.data()!);
  }

  Stream<UserModel?> streamUserProfile(String uid) {
    return _firestore.collection(_users).doc(uid).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      return _userFromMap(doc.id, doc.data()!);
    });
  }

  UserModel _userFromMap(String id, Map<String, dynamic> map) {
    final roleStr = map['role'] as String? ?? 'user';
    DateTime? createdAt;
    final c = map['createdAt'];
    if (c is Timestamp) {
      createdAt = c.toDate();
    } else if (c is DateTime) {
      createdAt = c;
    }
    return UserModel(
      id: id,
      email: map['email'] as String? ?? '',
      displayName: map['name'] as String?,
      photoUrl: map['photoUrl'] as String?,
      role: roleStr == 'admin' ? UserRole.admin : UserRole.user,
      purchasedCourses: List<String>.from(map['purchasedCourses'] as List? ?? []),
      createdAt: createdAt,
    );
  }

  Future<void> createOrUpdateUser({
    required String uid,
    required String email,
    String? name,
    String? photoUrl,
    UserRole role = UserRole.user,
  }) async {
    final ref = _firestore.collection(_users).doc(uid);
    final existing = await ref.get();
    final existingData = existing.data();

    // If user doesn't exist, create new
    if (!existing.exists || existingData == null) {
      await ref.set({
        'email': email,
        'name': (name?.isNotEmpty == true) ? name : email.split('@').first,
        'photoUrl': photoUrl,
        'role': role == UserRole.admin ? 'admin' : 'user',
        'purchasedCourses': [],
        'createdAt': FieldValue.serverTimestamp(),
      });
      return;
    }

    // Update name if empty or null
    final currentName = existingData['name'] as String?;
    if (currentName == null || currentName.isEmpty) {
      await ref.update({
        'name': (name?.isNotEmpty == true) ? name : email.split('@').first,
      });
    }
  }

  Future<void> updateUserProfile({
    required String uid,
    String? name,
    String? photoUrl,
  }) async {
    final ref = _firestore.collection(_users).doc(uid);
    final updateData = <String, dynamic>{};

    if (name != null && name.isNotEmpty) {
      updateData['name'] = name;
    }
    if (photoUrl != null) {
      updateData['photoUrl'] = photoUrl;
    }

    if (updateData.isNotEmpty) {
      await ref.update(updateData);
    }
  }

  /// All registered users — used by the admin dashboard for the user count.
  Stream<List<UserModel>> streamUsers() {
    return _firestore.collection(_users).snapshots().map((snap) =>
        snap.docs.map((d) => _userFromMap(d.id, d.data())).toList());
  }

  /// Deletes everything we hold for [uid]: their profile document and every
  /// mock-test result they recorded.
  ///
  /// Purchase records are deliberately **kept** — they are needed for
  /// accounting, tax and refund handling, and this is disclosed to users on the
  /// account-deletion page. They identify a purchase, not a live account.
  ///
  /// Must run while the user is still signed in; the security rules only permit
  /// a user to delete their own data.
  Future<void> deleteUserData(String uid) async {
    final results = await _firestore
        .collection('quizResults')
        .where('userId', isEqualTo: uid)
        .get();

    // A write batch is capped at 500 operations, so chunk it.
    const chunk = 400;
    for (var i = 0; i < results.docs.length; i += chunk) {
      final batch = _firestore.batch();
      for (final doc in results.docs.skip(i).take(chunk)) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }

    await _firestore.collection(_users).doc(uid).delete();
  }

  Future<void> addCourseToPurchased(String uid, String courseId) async {
    final ref = _firestore.collection(_users).doc(uid);
    await ref.update({
      'purchasedCourses': FieldValue.arrayUnion([courseId]),
    });
  }

  // ——— Courses ———
  Stream<List<CourseModel>> streamCourses() {
    return _firestore
        .collection(_courses)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => CourseModel.fromMap(d.id, d.data()))
            .toList());
  }

  Future<List<CourseModel>> getCourses() async {
    final snap = await _firestore
        .collection(_courses)
        .orderBy('createdAt', descending: true)
        .get();
    return snap.docs.map((d) => CourseModel.fromMap(d.id, d.data())).toList();
  }

  Future<void> addCourse(CourseModel course) async {
    await _firestore.collection(_courses).doc(course.id).set(course.toMap());
  }

  Future<void> updateCourse(CourseModel course) async {
    await _firestore.collection(_courses).doc(course.id).update(course.toMap());
  }

  Future<void> deleteCourse(String courseId) async {
    await _firestore.collection(_courses).doc(courseId).delete();
  }

  // Quizzes = courses with type test, optionally filtered by category
  Stream<List<CourseModel>> streamQuizzes({String? category}) {
    Query<Map<String, dynamic>> query = _firestore
        .collection(_courses)
        .where('type', isEqualTo: 'test');
    if (category != null && category != 'all') {
      query = query.where('category', isEqualTo: category);
    }
    return query
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => CourseModel.fromMap(d.id, d.data())).toList());
  }

  // Materials = courses with type pdf or video
  Stream<List<CourseModel>> streamMaterials({String? category}) {
    Query<Map<String, dynamic>> query = _firestore
        .collection(_courses)
        .where('type', whereIn: ['pdf', 'video']);
    if (category != null && category != 'all') {
      query = query.where('category', isEqualTo: category);
    }
    return query
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => CourseModel.fromMap(d.id, d.data())).toList());
  }

  Future<CourseModel?> getCourse(String courseId) async {
    final doc = await _firestore.collection(_courses).doc(courseId).get();
    if (!doc.exists || doc.data() == null) return null;
    return CourseModel.fromMap(doc.id, doc.data()!);
  }

  // ——— Purchases (revenue & sales source of truth) ———
  /// Records a completed purchase. Call after a successful payment.
  Future<void> recordPurchase({
    required String userId,
    required String courseId,
    required double amount,
    String? userEmail,
    String? courseTitle,
    String? paymentId,
  }) async {
    await _firestore.collection(_purchases).add({
      'userId': userId,
      'courseId': courseId,
      'amount': amount,
      'userEmail': userEmail,
      'courseTitle': courseTitle,
      'paymentId': paymentId,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<PurchaseModel>> streamPurchases() {
    return _firestore
        .collection(_purchases)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => PurchaseModel.fromMap(d.id, d.data()))
            .toList());
  }
}
