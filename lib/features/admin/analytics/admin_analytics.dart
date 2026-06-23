import 'package:rrb_course_app/core/models/course_model.dart';
import 'package:rrb_course_app/core/models/purchase_model.dart';
import 'package:rrb_course_app/features/auth/domain/models/user_model.dart';

/// A single course's sales performance.
class TopCourse {
  final String courseId;
  final String title;
  final int unitsSold;
  final double revenue;

  const TopCourse({
    required this.courseId,
    required this.title,
    required this.unitsSold,
    required this.revenue,
  });
}

/// One month's worth of revenue/sales — used by the trend chart.
class MonthBar {
  final String label; // e.g. "Jan"
  final double revenue;
  final int sales;

  const MonthBar({
    required this.label,
    required this.revenue,
    required this.sales,
  });
}

/// Aggregated admin analytics computed from the raw Firestore collections.
///
/// Notes on data limitations:
/// * Revenue & sales come from the `purchases` collection, which is written
///   when a payment succeeds. Purchases made before this collection existed
///   are not counted.
/// * Monthly new-user counts only include users that have a `createdAt` field
///   ([usersWithSignupDate]); accounts created before this field existed are
///   counted in [totalUsers] but not in the monthly figures.
class AdminAnalytics {
  final int totalUsers;
  final int newUsersThisMonth;
  final int newUsersPrevMonth;
  final int usersWithSignupDate;

  final double totalRevenue;
  final double revenueThisMonth;
  final double revenuePrevMonth;

  final int totalSales;
  final int salesThisMonth;
  final int salesPrevMonth;

  final List<TopCourse> topCourses; // sorted by unitsSold desc
  final List<MonthBar> monthlyTrend; // last 6 months, oldest → newest

  const AdminAnalytics({
    required this.totalUsers,
    required this.newUsersThisMonth,
    required this.newUsersPrevMonth,
    required this.usersWithSignupDate,
    required this.totalRevenue,
    required this.revenueThisMonth,
    required this.revenuePrevMonth,
    required this.totalSales,
    required this.salesThisMonth,
    required this.salesPrevMonth,
    required this.topCourses,
    required this.monthlyTrend,
  });

  static const _monthAbbr = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static DateTime _monthStart(DateTime d) => DateTime(d.year, d.month, 1);

  /// First day of the month `n` months away from [d] (negative = past).
  static DateTime _shiftMonth(DateTime d, int n) =>
      DateTime(d.year, d.month + n, 1);

  factory AdminAnalytics.from({
    required List<UserModel> users,
    required List<CourseModel> courses,
    required List<PurchaseModel> purchases,
    required DateTime now,
  }) {
    final titleById = {for (final c in courses) c.id: c.title};

    final thisMonthStart = _monthStart(now);
    final nextMonthStart = _shiftMonth(thisMonthStart, 1);
    final prevMonthStart = _shiftMonth(thisMonthStart, -1);

    bool inRange(DateTime? d, DateTime start, DateTime end) =>
        d != null && !d.isBefore(start) && d.isBefore(end);

    // ── Users ────────────────────────────────────────────────────────────
    final usersWithDate = users.where((u) => u.createdAt != null).toList();
    final newUsersThisMonth = usersWithDate
        .where((u) => inRange(u.createdAt, thisMonthStart, nextMonthStart))
        .length;
    final newUsersPrevMonth = usersWithDate
        .where((u) => inRange(u.createdAt, prevMonthStart, thisMonthStart))
        .length;

    // ── Revenue & sales (from purchases) ─────────────────────────────────
    double totalRevenue = 0, revenueThisMonth = 0, revenuePrevMonth = 0;
    int salesThisMonth = 0, salesPrevMonth = 0;
    for (final p in purchases) {
      totalRevenue += p.amount;
      if (inRange(p.createdAt, thisMonthStart, nextMonthStart)) {
        revenueThisMonth += p.amount;
        salesThisMonth++;
      } else if (inRange(p.createdAt, prevMonthStart, thisMonthStart)) {
        revenuePrevMonth += p.amount;
        salesPrevMonth++;
      }
    }

    // ── Top selling courses ──────────────────────────────────────────────
    final unitsByCourse = <String, int>{};
    final revenueByCourse = <String, double>{};
    final titleByCourse = <String, String>{};
    for (final p in purchases) {
      unitsByCourse.update(p.courseId, (v) => v + 1, ifAbsent: () => 1);
      revenueByCourse.update(p.courseId, (v) => v + p.amount,
          ifAbsent: () => p.amount);
      titleByCourse[p.courseId] =
          titleById[p.courseId] ?? p.courseTitle ?? p.courseId;
    }
    final topCourses = unitsByCourse.keys
        .map((id) => TopCourse(
              courseId: id,
              title: titleByCourse[id] ?? id,
              unitsSold: unitsByCourse[id]!,
              revenue: revenueByCourse[id] ?? 0,
            ))
        .toList()
      ..sort((a, b) {
        final byUnits = b.unitsSold.compareTo(a.unitsSold);
        return byUnits != 0 ? byUnits : b.revenue.compareTo(a.revenue);
      });

    // ── Monthly trend (last 6 months) ────────────────────────────────────
    final monthlyTrend = <MonthBar>[];
    for (var i = 5; i >= 0; i--) {
      final start = _shiftMonth(thisMonthStart, -i);
      final end = _shiftMonth(start, 1);
      double rev = 0;
      int sales = 0;
      for (final p in purchases) {
        if (inRange(p.createdAt, start, end)) {
          rev += p.amount;
          sales++;
        }
      }
      monthlyTrend.add(MonthBar(
        label: _monthAbbr[start.month - 1],
        revenue: rev,
        sales: sales,
      ));
    }

    return AdminAnalytics(
      totalUsers: users.length,
      newUsersThisMonth: newUsersThisMonth,
      newUsersPrevMonth: newUsersPrevMonth,
      usersWithSignupDate: usersWithDate.length,
      totalRevenue: totalRevenue,
      revenueThisMonth: revenueThisMonth,
      revenuePrevMonth: revenuePrevMonth,
      totalSales: purchases.length,
      salesThisMonth: salesThisMonth,
      salesPrevMonth: salesPrevMonth,
      topCourses: topCourses,
      monthlyTrend: monthlyTrend,
    );
  }
}
