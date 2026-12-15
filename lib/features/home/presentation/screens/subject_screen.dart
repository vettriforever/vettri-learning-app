import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:rrb_course_app/core/constants/exam_catalog.dart';
import 'package:rrb_course_app/features/home/presentation/widgets/option_list_scaffold.dart';

/// SSC / RRB → Mock Tests: pick a subject (Maths, Reasoning).
class SubjectScreen extends StatelessWidget {
  final String category; // 'ssc' or 'rrb'

  const SubjectScreen({super.key, required this.category});

  static const _style = {
    'Maths': (Icons.calculate_rounded, Color(0xFF1565C0), Color(0xFF42A5F5)),
    'Reasoning': (
      Icons.psychology_rounded,
      Color(0xFF6A1B9A),
      Color(0xFFAB47BC)
    ),
  };

  @override
  Widget build(BuildContext context) {
    final items = [
      for (final subject in ExamCatalog.subjects)
        OptionItem(
          title: subject,
          subtitle: 'Topic wise & full tests',
          icon: _style[subject]?.$1 ?? Icons.quiz_rounded,
          colorStart: _style[subject]?.$2 ?? const Color(0xFF9C27B0),
          colorEnd: _style[subject]?.$3 ?? const Color(0xFFBA68C8),
          onTap: () =>
              context.push('/category/$category/mock-tests/$subject'),
        ),
      // Catch-all so tests created before subjects existed stay reachable.
      OptionItem(
        title: 'All Mock Tests',
        subtitle: 'Every ${category.toUpperCase()} test',
        icon: Icons.list_alt_rounded,
        colorStart: const Color(0xFFE65100),
        colorEnd: const Color(0xFFFF7043),
        onTap: () => context.push('/quizzes', extra: {'category': category}),
      ),
    ];

    return OptionListScaffold(
      title: '${category.toUpperCase()} Mock Tests',
      headline: 'Select a subject to begin',
      gradient: categoryGradient(category),
      items: items,
    );
  }
}

/// SSC / RRB → Mock Tests → subject: pick Topic wise or Full Test.
class TestTypeScreen extends StatelessWidget {
  final String category;
  final String subject;

  const TestTypeScreen(
      {super.key, required this.category, required this.subject});

  @override
  Widget build(BuildContext context) {
    void open(String testType) => context.push('/quizzes', extra: {
          'category': category,
          'subject': subject,
          'testType': testType,
          'title': '$subject · $testType',
        });

    return OptionListScaffold(
      title: '${category.toUpperCase()} $subject',
      headline: 'Choose a test type',
      gradient: categoryGradient(category),
      items: [
        OptionItem(
          title: 'Topic wise',
          subtitle: 'Practice one topic at a time',
          icon: Icons.category_rounded,
          colorStart: const Color(0xFF2E7D32),
          colorEnd: const Color(0xFF66BB6A),
          onTap: () => open(ExamCatalog.topicWise),
        ),
        OptionItem(
          title: 'Full Test',
          subtitle: 'Complete $subject section tests',
          icon: Icons.assignment_turned_in_rounded,
          colorStart: const Color(0xFFE65100),
          colorEnd: const Color(0xFFFF7043),
          onTap: () => open(ExamCatalog.fullTest),
        ),
      ],
    );
  }
}
