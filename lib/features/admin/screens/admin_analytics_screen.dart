import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:rrb_course_app/features/admin/analytics/admin_analytics.dart';
import 'package:rrb_course_app/features/admin/analytics/analytics_providers.dart';

final _inr = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

String _money(double v) => _inr.format(v);

/// Compact currency for tight spaces (₹1.2k, ₹3.4L).
String _moneyCompact(double v) {
  if (v >= 10000000) return '₹${(v / 10000000).toStringAsFixed(1)}Cr';
  if (v >= 100000) return '₹${(v / 100000).toStringAsFixed(1)}L';
  if (v >= 1000) return '₹${(v / 1000).toStringAsFixed(1)}k';
  return '₹${v.toStringAsFixed(0)}';
}

class AdminAnalyticsScreen extends ConsumerWidget {
  const AdminAnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final analytics = ref.watch(adminAnalyticsProvider);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        backgroundColor: theme.colorScheme.surface,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        title: const Text('Analytics'),
      ),
      body: analytics.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not load analytics.\n$e',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium),
          ),
        ),
        data: (a) => _AnalyticsBody(a: a),
      ),
    );
  }
}

class _AnalyticsBody extends StatelessWidget {
  final AdminAnalytics a;
  const _AnalyticsBody({required this.a});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        // ── This month vs last month ─────────────────────────────────────
        const _SectionLabel('This month vs last month'),
        const SizedBox(height: 12),
        _CompareCard(
          icon: Icons.person_add_alt_1_rounded,
          color: const Color(0xFF6A1B9A),
          label: 'New Users',
          current: '${a.newUsersThisMonth}',
          currentValue: a.newUsersThisMonth.toDouble(),
          previousValue: a.newUsersPrevMonth.toDouble(),
          previousLabel: '${a.newUsersPrevMonth} last month',
        ),
        const SizedBox(height: 12),
        _CompareCard(
          icon: Icons.currency_rupee_rounded,
          color: const Color(0xFF2E7D32),
          label: 'Revenue',
          current: _money(a.revenueThisMonth),
          currentValue: a.revenueThisMonth,
          previousValue: a.revenuePrevMonth,
          previousLabel: '${_money(a.revenuePrevMonth)} last month',
        ),
        const SizedBox(height: 12),
        _CompareCard(
          icon: Icons.shopping_bag_rounded,
          color: const Color(0xFF1565C0),
          label: 'Sales',
          current: '${a.salesThisMonth}',
          currentValue: a.salesThisMonth.toDouble(),
          previousValue: a.salesPrevMonth.toDouble(),
          previousLabel: '${a.salesPrevMonth} last month',
        ),

        const SizedBox(height: 28),

        // ── All-time totals ──────────────────────────────────────────────
        const _SectionLabel('All-time totals'),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _TotalTile(
                icon: Icons.people_rounded,
                color: const Color(0xFF6A1B9A),
                value: '${a.totalUsers}',
                label: 'Users',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _TotalTile(
                icon: Icons.account_balance_wallet_rounded,
                color: const Color(0xFF2E7D32),
                value: _moneyCompact(a.totalRevenue),
                label: 'Revenue',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _TotalTile(
                icon: Icons.shopping_cart_rounded,
                color: const Color(0xFF1565C0),
                value: '${a.totalSales}',
                label: 'Sales',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _TotalTile(
                icon: Icons.sell_rounded,
                color: const Color(0xFFF57C00),
                value: _moneyCompact(
                    a.totalSales > 0 ? a.totalRevenue / a.totalSales : 0),
                label: 'Avg sale',
              ),
            ),
          ],
        ),

        const SizedBox(height: 28),

        // ── Revenue trend ────────────────────────────────────────────────
        const _SectionLabel('Revenue · last 6 months'),
        const SizedBox(height: 12),
        _TrendChart(bars: a.monthlyTrend),

        const SizedBox(height: 28),

        // ── Top selling courses ──────────────────────────────────────────
        const _SectionLabel('Top selling courses'),
        const SizedBox(height: 12),
        if (a.topCourses.isEmpty)
          _Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: Text('No sales yet',
                    style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant)),
              ),
            ),
          )
        else
          _Card(
            child: Column(
              children: [
                for (var i = 0; i < a.topCourses.length && i < 10; i++) ...[
                  if (i > 0)
                    Divider(
                        height: 1, color: theme.colorScheme.outlineVariant),
                  _TopCourseRow(rank: i + 1, course: a.topCourses[i]),
                ],
              ],
            ),
          ),

        const SizedBox(height: 20),

        // ── Data note ────────────────────────────────────────────────────
        Text(
          'Revenue & sales are recorded at purchase time. Monthly new-user '
          'counts cover ${a.usersWithSignupDate} of ${a.totalUsers} users that '
          'have a recorded signup date.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontStyle: FontStyle.italic,
          ),
        ),
      ],
    );
  }
}

// ── Section label ────────────────────────────────────────────────────────────
class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: Theme.of(context)
            .textTheme
            .titleMedium
            ?.copyWith(fontWeight: FontWeight.bold),
      );
}

// ── Bordered card shell ──────────────────────────────────────────────────────
class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

// ── Month-over-month comparison card ─────────────────────────────────────────
class _CompareCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String current;
  final double currentValue;
  final double previousValue;
  final String previousLabel;

  const _CompareCard({
    required this.icon,
    required this.color,
    required this.label,
    required this.current,
    required this.currentValue,
    required this.previousValue,
    required this.previousLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Delta %: vs previous month.
    double? deltaPct;
    if (previousValue > 0) {
      deltaPct = (currentValue - previousValue) / previousValue * 100;
    } else if (currentValue > 0) {
      deltaPct = 100; // grew from zero
    }
    final up = (deltaPct ?? 0) >= 0;
    final deltaColor = deltaPct == null
        ? theme.colorScheme.onSurfaceVariant
        : (up ? const Color(0xFF2E7D32) : const Color(0xFFD32F2F));

    return _Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 2),
                  Text(current,
                      style: theme.textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text(previousLabel,
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: deltaColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    deltaPct == null
                        ? Icons.remove_rounded
                        : (up
                            ? Icons.arrow_upward_rounded
                            : Icons.arrow_downward_rounded),
                    size: 14,
                    color: deltaColor,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    deltaPct == null
                        ? '—'
                        : '${deltaPct.abs().toStringAsFixed(0)}%',
                    style: theme.textTheme.labelMedium?.copyWith(
                        color: deltaColor, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── All-time total tile ──────────────────────────────────────────────────────
class _TotalTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String value;
  final String label;

  const _TotalTile({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value,
                      style: theme.textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  Text(label,
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Revenue trend bar chart (dependency-free) ────────────────────────────────
class _TrendChart extends StatelessWidget {
  final List<MonthBar> bars;
  const _TrendChart({required this.bars});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxRev = bars.fold<double>(0, (m, b) => b.revenue > m ? b.revenue : m);
    final hasData = maxRev > 0;

    return _Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
        child: SizedBox(
          height: 160,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: bars.map((b) {
              final frac = hasData ? b.revenue / maxRev : 0.0;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        b.revenue > 0 ? _moneyCompact(b.revenue) : '',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 9,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.visible,
                      ),
                      const SizedBox(height: 4),
                      // Bar grows to fill the available column height.
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: FractionallySizedBox(
                            heightFactor: frac == 0 ? 0.02 : frac,
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    theme.colorScheme.primary,
                                    theme.colorScheme.primary
                                        .withValues(alpha: 0.6),
                                  ],
                                ),
                                borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(6)),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(b.label,
                          style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant)),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

// ── Top course row ───────────────────────────────────────────────────────────
class _TopCourseRow extends StatelessWidget {
  final int rank;
  final TopCourse course;
  const _TopCourseRow({required this.rank, required this.course});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final medal = switch (rank) {
      1 => const Color(0xFFFFB300),
      2 => const Color(0xFF90A4AE),
      3 => const Color(0xFFA1887F),
      _ => theme.colorScheme.surfaceContainerHighest,
    };
    final onMedal = rank <= 3 ? Colors.white : theme.colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: medal, shape: BoxShape.circle),
            child: Text('$rank',
                style: theme.textTheme.labelMedium
                    ?.copyWith(color: onMedal, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(course.title,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                Text('${course.unitsSold} sold',
                    style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(_money(course.revenue),
              style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF2E7D32))),
        ],
      ),
    );
  }
}
