import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class GeneralScienceScreen extends StatelessWidget {
  const GeneralScienceScreen({super.key});

  static const _gradient = LinearGradient(
    colors: [Color(0xFF6A1B9A), Color(0xFFAB47BC)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    const testTypes = [
      _TestTypeItem(
        'Subject wise Test',
        'Practice by Physics, Chemistry, Biology',
        Icons.category_rounded,
        Color(0xFF1565C0),
        Color(0xFF42A5F5),
      ),
      _TestTypeItem(
        'Chapter wise Test',
        'Focus on specific chapters',
        Icons.menu_book_rounded,
        Color(0xFF2E7D32),
        Color(0xFF66BB6A),
      ),
      _TestTypeItem(
        'Sectional Test',
        'Full section mock tests',
        Icons.assignment_turned_in_rounded,
        Color(0xFFE65100),
        Color(0xFFFF7043),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('General Science'),
        backgroundColor: _gradient.colors.first,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            decoration: const BoxDecoration(gradient: _gradient),
            child: Text(
              'General Science for All Railway Exams',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: Colors.white.withValues(alpha: 0.9),
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: testTypes.length,
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final item = testTypes[index];
                return _TestTypeCard(
                  item: item,
                  onTap: () => context.push(
                    '/quizzes',
                    extra: {
                      'category': 'general_science',
                      'subCategory': item.name,
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TestTypeItem {
  final String name;
  final String description;
  final IconData icon;
  final Color colorStart;
  final Color colorEnd;

  const _TestTypeItem(
      this.name, this.description, this.icon, this.colorStart, this.colorEnd);
}

class _TestTypeCard extends StatelessWidget {
  final _TestTypeItem item;
  final VoidCallback onTap;

  const _TestTypeCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gradient = LinearGradient(
      colors: [item.colorStart, item.colorEnd],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: item.colorStart.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(item.icon, color: Colors.white, size: 30),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.description,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded,
                  color: Colors.white, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
