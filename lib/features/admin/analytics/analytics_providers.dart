import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rrb_course_app/core/di/providers.dart';
import 'package:rrb_course_app/core/models/course_model.dart';
import 'package:rrb_course_app/core/models/purchase_model.dart';
import 'package:rrb_course_app/features/admin/analytics/admin_analytics.dart';
import 'package:rrb_course_app/features/auth/domain/models/user_model.dart';

final _usersStreamProvider =
    StreamProvider.autoDispose<List<UserModel>>((ref) =>
        ref.watch(firestoreServiceProvider).streamUsers());

final _coursesStreamProvider =
    StreamProvider.autoDispose<List<CourseModel>>((ref) =>
        ref.watch(firestoreServiceProvider).streamCourses());

final _purchasesStreamProvider =
    StreamProvider.autoDispose<List<PurchaseModel>>((ref) =>
        ref.watch(firestoreServiceProvider).streamPurchases());

/// Combined admin analytics — loading until all three collections arrive,
/// error if any stream fails, otherwise the aggregated [AdminAnalytics].
final adminAnalyticsProvider =
    Provider.autoDispose<AsyncValue<AdminAnalytics>>((ref) {
  final users = ref.watch(_usersStreamProvider);
  final courses = ref.watch(_coursesStreamProvider);
  final purchases = ref.watch(_purchasesStreamProvider);

  for (final v in [users, courses, purchases]) {
    if (v.hasError) {
      return AsyncError(v.error!, v.stackTrace ?? StackTrace.current);
    }
  }

  if (users.isLoading || courses.isLoading || purchases.isLoading) {
    return const AsyncLoading();
  }

  return AsyncData(AdminAnalytics.from(
    users: users.value!,
    courses: courses.value!,
    purchases: purchases.value!,
    now: DateTime.now(),
  ));
});
