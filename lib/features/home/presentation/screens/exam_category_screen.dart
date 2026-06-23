import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class ExamCategoryScreen extends StatelessWidget {
  final String category; // 'ssc' or 'rrb'

  const ExamCategoryScreen({super.key, required this.category});

  String get _title => category.toUpperCase();

  LinearGradient get _gradient {
    if (category == 'ssc') {
      return const LinearGradient(
        colors: [Color(0xFF1565C0), Color(0xFF42A5F5)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
    }
    return const LinearGradient(
      colors: [Color(0xFF2E7D32), Color(0xFF66BB6A)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
  }

  @override
  Widget build(BuildContext context, ) {
    final theme = Theme.of(context);

    final items = [
      _ContentItem(
        icon: Icons.quiz_rounded,
        title: 'Mock Tests',
        subtitle: 'Practice quizzes',
        gradient: const LinearGradient(colors: [Color(0xFF9C27B0), Color(0xFFBA68C8)]),
        onTap: () => context.push('/quizzes', extra: {'category': category}),
      ),
      _ContentItem(
        icon: Icons.menu_book_rounded,
        title: 'Free Courses',
        subtitle: 'Explore free content',
        gradient: const LinearGradient(colors: [Color(0xFF2196F3), Color(0xFF64B5F6)]),
        onTap: () => context.push('/courses/free', extra: {'category': category}),
      ),
      _ContentItem(
        icon: Icons.paid_rounded,
        title: 'Paid Courses',
        subtitle: 'Premium courses',
        gradient: const LinearGradient(colors: [Color(0xFF4CAF50), Color(0xFF81C784)]),
        onTap: () => context.push('/courses/paid', extra: {'category': category}),
      ),
      _ContentItem(
        icon: Icons.description_rounded,
        title: 'PDF Materials',
        subtitle: 'Study materials',
        gradient: const LinearGradient(colors: [Color(0xFFFF9800), Color(0xFFFFB74D)]),
        onTap: () => context.push('/courses/pdf', extra: {'category': category}),
      ),
      _ContentItem(
        icon: Icons.video_library_rounded,
        title: 'Video Courses',
        subtitle: 'Watch and learn',
        gradient: const LinearGradient(colors: [Color(0xFFE91E63), Color(0xFFF06292)]),
        onTap: () => context.push('/courses/video', extra: {'category': category}),
      ),
      _ContentItem(
        icon: Icons.shopping_bag_rounded,
        title: 'Purchased',
        subtitle: 'Your purchases',
        gradient: const LinearGradient(colors: [Color(0xFF00BCD4), Color(0xFF4DD0E1)]),
        onTap: () => context.go('/purchased'),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(_title),
        backgroundColor: _gradient.colors.first,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            decoration: BoxDecoration(gradient: _gradient),
            child: Text(
              'Choose what you want to study',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: Colors.white.withValues(alpha: 0.9),
              ),
            ),
          ),
          Expanded(
            child: GridView.count(
              padding: const EdgeInsets.all(20),
              crossAxisCount: 2,
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
              childAspectRatio: 1.1,
              children: items.map((item) => _ContentCard(item: item)).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _ContentItem {
  final IconData icon;
  final String title;
  final String subtitle;
  final LinearGradient gradient;
  final VoidCallback onTap;

  const _ContentItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.gradient,
    required this.onTap,
  });
}

class _ContentCard extends StatelessWidget {
  final _ContentItem item;

  const _ContentCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: item.onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(
            gradient: item.gradient,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: item.gradient.colors.first.withValues(alpha: 0.3),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(item.icon, color: Colors.white, size: 28),
              ),
              const Spacer(),
              Text(
                item.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                item.subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
