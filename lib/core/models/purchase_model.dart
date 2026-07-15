import 'package:cloud_firestore/cloud_firestore.dart';

/// A completed course purchase, recorded when a Google Play Billing purchase
/// succeeds. This is the source of truth for revenue & sales analytics.
class PurchaseModel {
  final String id;
  final String userId;
  final String? userEmail;
  final String courseId;
  final String? courseTitle;
  final double amount; // actual amount paid (₹)
  final String? paymentId; // Google Play purchase id
  final DateTime? createdAt;

  const PurchaseModel({
    required this.id,
    required this.userId,
    required this.courseId,
    required this.amount,
    this.userEmail,
    this.courseTitle,
    this.paymentId,
    this.createdAt,
  });

  static PurchaseModel fromMap(String id, Map<String, dynamic> map) {
    DateTime? createdAt;
    final c = map['createdAt'];
    if (c is Timestamp) {
      createdAt = c.toDate();
    } else if (c is DateTime) {
      createdAt = c;
    }
    return PurchaseModel(
      id: id,
      userId: map['userId'] as String? ?? '',
      courseId: map['courseId'] as String? ?? '',
      amount: (map['amount'] as num?)?.toDouble() ?? 0,
      userEmail: map['userEmail'] as String?,
      courseTitle: map['courseTitle'] as String?,
      paymentId: map['paymentId'] as String?,
      createdAt: createdAt,
    );
  }
}
