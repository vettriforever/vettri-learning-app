import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rrb_course_app/core/di/providers.dart';
import 'package:rrb_course_app/core/models/quiz_model.dart';

class QuizListScreen extends ConsumerStatefulWidget {
  /// '', 'rrb', 'ssc' or 'general_science'. When set, only that category's
  /// quizzes are shown.
  final String category;

  /// Initial General-Science sub-category to filter by (optional).
  final String subCategory;

  /// SSC / RRB filters (see ExamCatalog); empty means "any".
  final String subject;
  final String testType;
  final String exam;

  /// Overrides the default category-based title when non-empty.
  final String title;

  const QuizListScreen({
    super.key,
    this.category = '',
    this.subCategory = '',
    this.subject = '',
    this.testType = '',
    this.exam = '',
    this.title = '',
  });

  @override
  ConsumerState<QuizListScreen> createState() => _QuizListScreenState();
}

class _QuizListScreenState extends ConsumerState<QuizListScreen> {
  late String _genSub; // 'all' or a specific sub-category
  String _language = 'all'; // 'all' or a key of kQuizLanguages

  bool get _isGeneral => widget.category == 'general_science';

  @override
  void initState() {
    super.initState();
    _genSub = widget.subCategory.isEmpty ? 'all' : widget.subCategory;
  }

  String get _titleText {
    if (widget.title.isNotEmpty) return widget.title;
    switch (widget.category) {
      case 'rrb':
        return 'RRB Mock Tests';
      case 'ssc':
        return 'SSC Mock Tests';
      case 'general_science':
        return 'General Science';
      default:
        return 'Quiz Tests';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quizService = ref.watch(quizServiceProvider);
    final user = ref.watch(currentUserProvider).valueOrNull;
    final purchasedIds = user?.purchasedCourses ?? const <String>[];
    final isAdmin = user?.isAdmin ?? false;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
              theme.colorScheme.surface,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 12, 8),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.quiz_rounded,
                          color: theme.colorScheme.primary),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(_titleText,
                          style: theme.textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold)),
                    ),
                    IconButton(
                      tooltip: 'History',
                      onPressed: () => context.push('/quiz-history'),
                      icon: const Icon(Icons.history),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: StreamBuilder<List<QuizModel>>(
                  stream: quizService.streamQuizzes(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    var quizzes = snapshot.data ?? [];

                    // Scope to the selected category.
                    if (widget.category.isNotEmpty) {
                      quizzes = quizzes
                          .where((q) => q.category == widget.category)
                          .toList();
                    }
                    if (widget.subject.isNotEmpty) {
                      quizzes = quizzes
                          .where((q) => q.subject == widget.subject)
                          .toList();
                    }
                    if (widget.testType.isNotEmpty) {
                      quizzes = quizzes
                          .where((q) => q.testType == widget.testType)
                          .toList();
                    }
                    if (widget.exam.isNotEmpty) {
                      quizzes =
                          quizzes.where((q) => q.exam == widget.exam).toList();
                    }

                    // Sub-category chips (General Science only).
                    List<String> subs = const [];
                    if (_isGeneral) {
                      subs = quizzes
                          .map((q) => q.subCategory)
                          .where((s) => s.isNotEmpty)
                          .toSet()
                          .toList()
                        ..sort();
                      if (_genSub != 'all') {
                        quizzes = quizzes
                            .where((q) => q.subCategory == _genSub)
                            .toList();
                      }
                    }

                    if (_language != 'all') {
                      quizzes = quizzes
                          .where((q) => q.language == _language)
                          .toList();
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          height: 44,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            padding:
                                const EdgeInsets.symmetric(horizontal: 20),
                            children: [
                              Center(
                                child: Icon(Icons.translate_rounded,
                                    size: 20,
                                    color: theme.colorScheme.primary),
                              ),
                              const SizedBox(width: 8),
                              _FilterChip(
                                label: 'All languages',
                                selected: _language == 'all',
                                onTap: () =>
                                    setState(() => _language = 'all'),
                              ),
                              for (final l in kQuizLanguages.entries) ...[
                                const SizedBox(width: 8),
                                _FilterChip(
                                  label: l.value,
                                  selected: _language == l.key,
                                  onTap: () =>
                                      setState(() => _language = l.key),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (_isGeneral && subs.isNotEmpty)
                          SizedBox(
                            height: 44,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 20),
                              children: [
                                _FilterChip(
                                  label: 'All',
                                  selected: _genSub == 'all',
                                  onTap: () =>
                                      setState(() => _genSub = 'all'),
                                ),
                                for (final s in subs) ...[
                                  const SizedBox(width: 8),
                                  _FilterChip(
                                    label: s,
                                    selected: _genSub == s,
                                    onTap: () => setState(() => _genSub = s),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: quizzes.isEmpty
                              ? Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.quiz_outlined,
                                          size: 64,
                                          color: theme
                                              .colorScheme.onSurfaceVariant),
                                      const SizedBox(height: 12),
                                      Text('No quizzes here yet',
                                          style: theme.textTheme.titleMedium),
                                    ],
                                  ),
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(
                                      20, 0, 20, 20),
                                  itemCount: quizzes.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 12),
                                  itemBuilder: (context, i) {
                                    final q = quizzes[i];
                                    final locked = q.isPaid &&
                                        !isAdmin &&
                                        !purchasedIds.contains(q.id);
                                    return _QuizCard(
                                      isPaid: q.isPaid,
                                      price: q.price,
                                      locked: locked,
                                      title: q.title,
                                      language: q.language == 'ta'
                                          ? 'தமிழ்'
                                          : 'English',
                                      questions: q.totalQuestions,
                                      duration: q.duration,
                                      tag: _isGeneral
                                          ? q.subCategory
                                          : widget.subject.isNotEmpty ||
                                                  widget.exam.isNotEmpty
                                              ? ''
                                              : q.category,
                                      description: q.description.isEmpty
                                          ? '${q.totalMarks} marks'
                                          : q.description,
                                      onTap: () => context.push(locked
                                          ? '/pay-quiz/${q.id}'
                                          : '/quiz/${q.id}'),
                                    );
                                  },
                                ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FilterChip(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}

class _QuizCard extends StatelessWidget {
  final String title;
  final String language;
  final int questions;
  final int duration;
  final String description;
  final String tag;
  final bool isPaid;
  final double price;
  final bool locked; // paid and not yet bought
  final VoidCallback onTap;

  const _QuizCard({
    required this.title,
    required this.language,
    required this.questions,
    required this.duration,
    required this.description,
    required this.tag,
    required this.isPaid,
    required this.price,
    required this.locked,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.shadow.withValues(alpha: 0.1),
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
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.quiz_rounded,
                      color: Colors.orange, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(title,
                                style: theme.textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w600)),
                          ),
                          if (tag.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(tag.toUpperCase(),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.primary,
                                      fontWeight: FontWeight.bold)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 8),
                      Wrap(
                        runSpacing: 6,
                        children: [
                          _InfoChip(
                              icon: Icons.help_outline, label: '$questions Q'),
                          const SizedBox(width: 8),
                          _InfoChip(
                              icon: Icons.timer_outlined,
                              label: '$duration min'),
                          const SizedBox(width: 8),
                          _InfoChip(
                              icon: Icons.translate_rounded, label: language),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: (isPaid ? Colors.green : Colors.grey)
                                  .withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              !isPaid
                                  ? 'FREE'
                                  : locked
                                      ? '₹${price.toStringAsFixed(0)}'
                                      : 'UNLOCKED',
                              style: theme.textTheme.labelSmall?.copyWith(
                                  color: isPaid
                                      ? Colors.green.shade700
                                      : Colors.grey.shade700,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(locked ? Icons.lock : Icons.chevron_right,
                    color: locked
                        ? Colors.orange
                        : theme.colorScheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context)
            .colorScheme
            .surfaceContainerHighest
            .withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon,
              size: 14,
              color: Theme.of(context).colorScheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    );
  }
}
