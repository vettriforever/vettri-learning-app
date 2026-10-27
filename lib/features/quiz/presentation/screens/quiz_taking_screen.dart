import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:rrb_course_app/core/di/providers.dart';
import 'package:rrb_course_app/core/models/quiz_model.dart';

class QuizTakingScreen extends ConsumerStatefulWidget {
  final String quizId;

  const QuizTakingScreen({super.key, required this.quizId});

  @override
  ConsumerState<QuizTakingScreen> createState() => _QuizTakingScreenState();
}

class _QuizTakingScreenState extends ConsumerState<QuizTakingScreen> {
  QuizModel? _quiz;
  bool _loading = true;
  String? _error;

  final Map<int, int> _answers = {}; // questionIndex -> optionIndex (0..3)
  Timer? _timer;
  int _remainingSeconds = 0;
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final quiz = await ref.read(quizServiceProvider).getQuiz(widget.quizId);
      if (!mounted) return;
      if (quiz == null || quiz.questions.isEmpty) {
        setState(() {
          _loading = false;
          _error = quiz == null
              ? 'Quiz not found.'
              : 'This quiz has no questions yet.';
        });
        return;
      }
      if (quiz.isPaid) {
        final user = await ref.read(currentUserProvider.future);
        if (!mounted) return;
        final unlocked = (user?.isAdmin ?? false) ||
            (user?.purchasedCourses.contains(quiz.id) ?? false);
        if (!unlocked) {
          setState(() {
            _loading = false;
            _error = 'This is a paid mock test. Unlock it from the test list '
                'to take it.';
          });
          return;
        }
      }
      setState(() {
        _quiz = quiz;
        _loading = false;
        _remainingSeconds = quiz.duration * 60;
      });
      _startTimer();
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load quiz: $e';
        });
      }
    }
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        if (_remainingSeconds > 0) {
          _remainingSeconds--;
        } else {
          _submit();
        }
      });
    });
  }

  String _formatTime(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Future<void> _submit() async {
    if (_submitted) return;
    _submitted = true;
    _timer?.cancel();

    final quiz = _quiz!;
    const letters = ['A', 'B', 'C', 'D'];
    int correct = 0;
    int obtained = 0;
    int total = 0;
    for (var i = 0; i < quiz.questions.length; i++) {
      final q = quiz.questions[i];
      total += q.marks;
      final sel = _answers[i];
      if (sel != null && letters[sel] == q.correctAnswer) {
        correct++;
        obtained += q.marks;
      }
    }
    final totalQ = quiz.questions.length;
    final percentage = totalQ == 0 ? 0.0 : (correct / totalQ) * 100;

    final userId = ref.read(currentUserProvider).valueOrNull?.id ??
        FirebaseAuth.instance.currentUser?.uid;
    var saved = false;
    if (userId != null) {
      try {
        await ref.read(quizServiceProvider).saveQuizResult(
              quizId: quiz.id,
              quizTitle: quiz.title,
              userId: userId,
              totalQuestions: totalQ,
              correctAnswers: correct,
              obtainedMarks: obtained,
              totalMarks: total,
            );
        saved = true;
      } catch (e) {
        // Don't block showing the result, but surface that history wasn't
        // updated so the user can retake when back online.
        debugPrint('saveQuizResult failed: $e');
      }
    }

    if (!mounted) return;
    context.pushReplacement('/quiz-result', extra: {
      'quizId': quiz.id,
      'total': totalQ,
      'correct': correct,
      'percentage': percentage,
      'obtainedMarks': obtained,
      'totalMarks': total,
      'saved': saved,
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(_error!)),
      );
    }

    final quiz = _quiz!;
    final answered = _answers.length;
    final total = quiz.questions.length;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // ── Header (timer + progress) ──────────────────────────────
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                boxShadow: [
                  BoxShadow(
                      color: theme.colorScheme.shadow.withValues(alpha: 0.1),
                      blurRadius: 10),
                ],
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: _showExitDialog,
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text('$answered of $total answered',
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        LinearProgressIndicator(
                          value: total == 0 ? 0 : answered / total,
                          backgroundColor:
                              theme.colorScheme.surfaceContainerHighest,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: _remainingSeconds < 60
                          ? Colors.red.withValues(alpha: 0.15)
                          : theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.timer,
                            size: 18,
                            color: _remainingSeconds < 60
                                ? Colors.red
                                : theme.colorScheme.primary),
                        const SizedBox(width: 4),
                        Text(_formatTime(_remainingSeconds),
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: _remainingSeconds < 60
                                    ? Colors.red
                                    : theme.colorScheme.primary)),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ── Questions ──────────────────────────────────────────────
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: total,
                itemBuilder: (context, i) {
                  final q = quiz.questions[i];
                  final options = [q.optionA, q.optionB, q.optionC, q.optionD];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border:
                          Border.all(color: theme.colorScheme.outlineVariant),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Q${i + 1}. ${q.questionText}',
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 12),
                        ...List.generate(4, (idx) {
                          if (options[idx].trim().isEmpty) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _OptionTile(
                              label: ['A', 'B', 'C', 'D'][idx],
                              text: options[idx],
                              selected: _answers[i] == idx,
                              onTap: () =>
                                  setState(() => _answers[i] = idx),
                            ),
                          );
                        }),
                      ],
                    ),
                  );
                },
              ),
            ),

            // ── Submit ─────────────────────────────────────────────────
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                boxShadow: [
                  BoxShadow(
                      color: theme.colorScheme.shadow.withValues(alpha: 0.1),
                      blurRadius: 10,
                      offset: const Offset(0, -5)),
                ],
              ),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _confirmSubmit,
                  style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14)),
                  child: const Text('Submit'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmSubmit() async {
    final total = _quiz!.questions.length;
    final unanswered = total - _answers.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Submit quiz?'),
        content: Text(unanswered > 0
            ? '$unanswered question(s) are unanswered. Submit anyway?'
            : 'Submit your answers and see the result?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Submit')),
        ],
      ),
    );
    if (ok == true) _submit();
  }

  void _showExitDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Exit Quiz?'),
        content: const Text('Your progress will be lost. Are you sure?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.pop();
            },
            child: const Text('Exit'),
          ),
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  final String label;
  final String text;
  final bool selected;
  final VoidCallback onTap;

  const _OptionTile({
    required this.label,
    required this.text,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.primary;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected
                ? color.withValues(alpha: 0.12)
                : theme.colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? color : Colors.transparent,
              width: 2,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: selected
                      ? color
                      : theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Text(label,
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: selected
                              ? Colors.white
                              : theme.colorScheme.onSurfaceVariant)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(text,
                    style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.normal)),
              ),
              if (selected) Icon(Icons.check_circle, color: color, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
