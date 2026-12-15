import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rrb_course_app/core/constants/exam_catalog.dart';
import 'package:rrb_course_app/core/di/providers.dart';
import 'package:rrb_course_app/core/models/quiz_model.dart';
import 'package:rrb_course_app/features/home/presentation/widgets/option_list_scaffold.dart';

/// SSC / RRB → Free Course: previous-year papers or free study material.
class FreeCourseScreen extends StatelessWidget {
  final String category; // 'ssc' or 'rrb'

  const FreeCourseScreen({super.key, required this.category});

  @override
  Widget build(BuildContext context) {
    return OptionListScaffold(
      title: '${category.toUpperCase()} Free Course',
      headline: 'Free practice and study material',
      gradient: categoryGradient(category),
      items: [
        OptionItem(
          title: 'PYP Questions',
          subtitle: 'Previous year papers, exam wise',
          icon: Icons.history_edu_rounded,
          colorStart: const Color(0xFFE65100),
          colorEnd: const Color(0xFFFF7043),
          onTap: () => context.push('/category/$category/pyp'),
        ),
        OptionItem(
          title: 'Free Study Material',
          subtitle: 'Free PDFs and videos',
          icon: Icons.menu_book_rounded,
          colorStart: const Color(0xFF2196F3),
          colorEnd: const Color(0xFF64B5F6),
          onTap: () =>
              context.push('/courses/free', extra: {'category': category}),
        ),
      ],
    );
  }
}

/// SSC / RRB → Free Course → PYP Questions: one folder per exam.
class PypExamScreen extends ConsumerWidget {
  final String category;

  const PypExamScreen({super.key, required this.category});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quizService = ref.watch(quizServiceProvider);

    return StreamBuilder<List<QuizModel>>(
      stream: quizService.streamQuizzes(),
      builder: (context, snapshot) {
        final papers = (snapshot.data ?? const <QuizModel>[]).where((q) =>
            q.category == category && q.testType == ExamCatalog.pyp);

        // Catalog exams first, then any extra exam names found in the data.
        final exams = [
          ...ExamCatalog.examsFor(category),
          ...{for (final q in papers) q.exam}.where((e) =>
              e.isNotEmpty && !ExamCatalog.examsFor(category).contains(e)),
        ];

        return OptionListScaffold(
          title: '${category.toUpperCase()} PYP Questions',
          headline: 'Previous year papers by exam',
          gradient: categoryGradient(category),
          items: [
            for (final exam in exams)
              OptionItem(
                title: '${category.toUpperCase()} $exam',
                subtitle: snapshot.hasData
                    ? _paperCount(papers.where((q) => q.exam == exam).length)
                    : null,
                icon: Icons.folder_rounded,
                colorStart: const Color(0xFFF57C00),
                colorEnd: const Color(0xFFFFB74D),
                onTap: () => context.push('/quizzes', extra: {
                  'category': category,
                  'testType': ExamCatalog.pyp,
                  'exam': exam,
                  'title': '${category.toUpperCase()} $exam PYP',
                }),
              ),
          ],
        );
      },
    );
  }

  static String _paperCount(int n) => '$n paper${n == 1 ? '' : 's'}';
}
