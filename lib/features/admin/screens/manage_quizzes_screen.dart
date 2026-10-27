import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rrb_course_app/core/di/providers.dart';
import 'package:rrb_course_app/core/models/quiz_model.dart';
import 'package:rrb_course_app/features/admin/widgets/quiz_pricing_dialog.dart';

class ManageQuizzesScreen extends ConsumerWidget {
  const ManageQuizzesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final quizService = ref.watch(quizServiceProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Manage Quizzes')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/admin/quizzes/create'),
        icon: const Icon(Icons.add),
        label: const Text('Create Quiz'),
      ),
      body: StreamBuilder<List<QuizModel>>(
        stream: quizService.streamQuizzes(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          final quizzes = snapshot.data ?? [];
          if (quizzes.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.quiz_outlined,
                      size: 64, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(height: 12),
                  Text('No quizzes yet',
                      style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text('Tap "Create Quiz" to add your first mock test.',
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            itemCount: quizzes.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              final q = quizzes[i];
              return Card(
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: CircleAvatar(
                    backgroundColor:
                        theme.colorScheme.primary.withValues(alpha: 0.12),
                    child: Icon(Icons.quiz_rounded,
                        color: theme.colorScheme.primary),
                  ),
                  title: Text(q.title,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                      '${q.totalQuestions} Q · ${q.duration} min · ${q.totalMarks} marks'
                      ' · ${quizPriceLabel(q)}'),
                  onTap: () => showQuizPricingDialog(context, ref, q),
                  trailing: IconButton(
                    icon: Icon(Icons.delete_outline,
                        color: theme.colorScheme.error),
                    onPressed: () => _confirmDelete(context, ref, q),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(
      BuildContext context, WidgetRef ref, QuizModel quiz) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete quiz?'),
        content: Text('"${quiz.title}" will be permanently removed.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(quizServiceProvider).deleteQuiz(quiz.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Deleted "${quiz.title}"')));
      }
    }
  }
}
