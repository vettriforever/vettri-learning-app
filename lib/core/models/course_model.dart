import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore-aligned course model.
/// type: pdf | video | test
/// category: ssc | rrb | general_science | all
class CourseModel {
  final String id;
  final String title;
  final String description;
  final String type; // pdf, video, test
  final bool isPaid;
  final double price;
  final String? contentUrl;
  final DateTime? createdAt;
  final String category; // ssc, rrb, general_science, all

  const CourseModel({
    required this.id,
    required this.title,
    required this.description,
    required this.type,
    required this.isPaid,
    this.price = 0,
    this.contentUrl,
    this.createdAt,
    this.category = 'all',
  });

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'description': description,
      'type': type,
      'isPaid': isPaid,
      'price': price,
      'contentUrl': contentUrl,
      'createdAt': createdAt ?? DateTime.now(),
      'category': category,
    };
  }

  static CourseModel fromMap(String id, Map<String, dynamic> map) {
    DateTime? createdAt;
    final c = map['createdAt'];
    if (c != null) {
      if (c is Timestamp) {
        createdAt = c.toDate();
      } else if (c is DateTime) {
        createdAt = c;
      }
    }
    return CourseModel(
      id: id,
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      type: map['type'] as String? ?? 'pdf',
      isPaid: map['isPaid'] as bool? ?? false,
      price: (map['price'] as num?)?.toDouble() ?? 0,
      contentUrl: map['contentUrl'] as String?,
      createdAt: createdAt,
      category: map['category'] as String? ?? 'all',
    );
  }

  CourseModel copyWith({
    String? id,
    String? title,
    String? description,
    String? type,
    bool? isPaid,
    double? price,
    String? contentUrl,
    DateTime? createdAt,
    String? category,
  }) {
    return CourseModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      type: type ?? this.type,
      isPaid: isPaid ?? this.isPaid,
      price: price ?? this.price,
      contentUrl: contentUrl ?? this.contentUrl,
      createdAt: createdAt ?? this.createdAt,
      category: category ?? this.category,
    );
  }
}
