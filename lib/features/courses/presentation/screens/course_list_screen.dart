import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rrb_course_app/core/di/providers.dart';
import 'package:rrb_course_app/core/models/course_model.dart';

class CourseListScreen extends ConsumerWidget {
  const CourseListScreen({super.key, required this.filterType, this.category = ''});
  final String filterType;

  /// '', 'rrb', 'ssc' or 'general_science'. When set, only courses in that
  /// category (or tagged 'all') are shown.
  final String category;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final firestore = ref.watch(firestoreServiceProvider);
    final userAsync = ref.watch(currentUserProvider);
    final purchasedIds = userAsync.valueOrNull?.purchasedCourses ?? [];
    final theme = Theme.of(context);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // Modern App Bar
          SliverAppBar(
            expandedHeight: 120,
            floating: false,
            pinned: true,
            leading: IconButton(
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.arrow_back, color: theme.colorScheme.onSurface),
              ),
              onPressed: () => context.pop(),
            ),
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                _title(),
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              titlePadding: const EdgeInsets.only(left: 16, bottom: 16),
            ),
          ),
          // Course List
          StreamBuilder<List<CourseModel>>(
            stream: firestore.streamCourses(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              var list = snapshot.data ?? [];
              list = _filter(list, filterType);
              if (category.isNotEmpty) {
                list = list
                    .where((c) => c.category == category || c.category == 'all')
                    .toList();
              }
              if (list.isEmpty) {
                return SliverFillRemaining(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _getEmptyIcon(),
                          size: 64,
                          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No courses found',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return SliverPadding(
                padding: const EdgeInsets.all(16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final course = list[index];
                      final locked = course.isPaid && !purchasedIds.contains(course.id);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _CourseListCard(
                          course: course,
                          locked: locked,
                          onTap: () => context.push('/course/${course.id}'),
                        ),
                      );
                    },
                    childCount: list.length,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  IconData _getEmptyIcon() {
    switch (filterType) {
      case 'free': return Icons.menu_book_outlined;
      case 'free_video': return Icons.video_library_outlined;
      case 'paid': return Icons.paid_outlined;
      case 'pdf': return Icons.description_outlined;
      case 'video': return Icons.video_library_outlined;
      case 'test': return Icons.quiz_outlined;
      default: return Icons.school_outlined;
    }
  }

  String _title() {
    switch (filterType) {
      case 'free': return 'Free Courses';
      case 'free_video': return 'Free Videos';
      case 'paid': return 'Paid Courses';
      case 'pdf': return 'PDF Materials';
      case 'video': return 'Video Courses';
      case 'test': return 'Tests';
      default: return 'Courses';
    }
  }

  List<CourseModel> _filter(List<CourseModel> list, String type) {
    switch (type) {
      case 'free':
        return list.where((c) => !c.isPaid).toList();
      case 'free_video':
        return list.where((c) => !c.isPaid && c.type == 'video').toList();
      case 'paid':
        return list.where((c) => c.isPaid).toList();
      case 'pdf':
      case 'video':
      case 'test':
        return list.where((c) => c.type == type).toList();
      default:
        return list;
    }
  }
}

class _CourseListCard extends StatelessWidget {
  final CourseModel course;
  final bool locked;
  final VoidCallback onTap;

  const _CourseListCard({
    required this.course,
    required this.locked,
    required this.onTap,
  });

  IconData _getTypeIcon(String type) {
    switch (type.toLowerCase()) {
      case 'pdf': return Icons.picture_as_pdf_rounded;
      case 'video': return Icons.play_circle_rounded;
      case 'test': return Icons.quiz_rounded;
      default: return Icons.book_rounded;
    }
  }

  Color _getTypeColor(BuildContext context, String type) {
    switch (type.toLowerCase()) {
      case 'pdf': return Colors.red.shade400;
      case 'video': return Colors.blue.shade400;
      case 'test': return Colors.orange.shade400;
      default: return Theme.of(context).colorScheme.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final typeColor = _getTypeColor(context, course.type);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.shadow.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Type Icon
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: typeColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(_getTypeIcon(course.type), color: typeColor, size: 28),
                ),
                const SizedBox(width: 16),
                // Content
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              course.title,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (locked)
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: Colors.orange.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Icon(Icons.lock, size: 16, color: Colors.orange),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        course.description,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: typeColor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              course.type.toUpperCase(),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: typeColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: course.isPaid
                                  ? Colors.green.withValues(alpha: 0.15)
                                  : Colors.grey.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              course.isPaid ? '₹${course.price.toStringAsFixed(0)}' : 'FREE',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: course.isPaid ? Colors.green.shade700 : Colors.grey.shade600,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
