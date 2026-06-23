import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rrb_course_app/core/constants/billing_tiers.dart';
import 'package:rrb_course_app/core/di/providers.dart';
import 'package:rrb_course_app/core/models/course_model.dart';
import 'package:rrb_course_app/core/services/firestore_service.dart';

// ── Category tabs ─────────────────────────────────────────────────────────────
const _quizCategories = [
  ('rrb',             'RRB',             Icons.train_rounded,   Color(0xFF2E7D32)),
  ('ssc',             'SSC',             Icons.school_rounded,  Color(0xFF1565C0)),
  ('general_science', 'General Science', Icons.science_rounded, Color(0xFF6A1B9A)),
];

class ManageCoursesScreen extends ConsumerStatefulWidget {
  const ManageCoursesScreen({super.key});

  @override
  ConsumerState<ManageCoursesScreen> createState() => _ManageCoursesScreenState();
}

class _ManageCoursesScreenState extends ConsumerState<ManageCoursesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _quizCategories.length, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final firestore = ref.watch(firestoreServiceProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        title: const Text('Manage Quizzes'),
        bottom: TabBar(
          controller: _tabController,
          tabs: _quizCategories
              .map((c) => Tab(icon: Icon(c.$3, size: 20), text: c.$2))
              .toList(),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: _quizCategories
            .map((cat) => _QuizCategoryTab(
                  categoryKey: cat.$1,
                  categoryLabel: cat.$2,
                  categoryColor: cat.$4,
                  firestore: firestore,
                  ref: ref,
                ))
            .toList(),
      ),
    );
  }
}

// ── Per-category tab ──────────────────────────────────────────────────────────
class _QuizCategoryTab extends StatelessWidget {
  final String categoryKey;
  final String categoryLabel;
  final Color categoryColor;
  final FirestoreService firestore;
  final WidgetRef ref;

  const _QuizCategoryTab({
    required this.categoryKey,
    required this.categoryLabel,
    required this.categoryColor,
    required this.firestore,
    required this.ref,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StreamBuilder<List<CourseModel>>(
        stream: firestore.streamQuizzes(category: categoryKey),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final quizzes = snapshot.data ?? [];

          if (quizzes.isEmpty) {
            return _EmptyState(
              label: categoryLabel,
              color: categoryColor,
              onAdd: () => _showQuizForm(context, null),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: quizzes.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final q = quizzes[index];
              return _QuizCard(
                quiz: q,
                color: categoryColor,
                onEdit: () => _showQuizForm(context, q),
                onDelete: () => _confirmDelete(context, q.id),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showQuizForm(context, null),
        backgroundColor: categoryColor,
        icon: const Icon(Icons.add),
        label: const Text('Add Quiz'),
      ),
    );
  }

  void _showQuizForm(BuildContext context, CourseModel? existing) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _QuizFormSheet(
        existing: existing,
        categoryKey: categoryKey,
        categoryLabel: categoryLabel,
        categoryColor: categoryColor,
        firestore: firestore,
        ref: ref,
      ),
    );
  }

  void _confirmDelete(BuildContext context, String id) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete Quiz'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              await firestore.deleteCourse(id);
              if (context.mounted) Navigator.pop(ctx);
            },
            style: FilledButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}

// ── Quiz card ─────────────────────────────────────────────────────────────────
class _QuizCard extends StatelessWidget {
  final CourseModel quiz;
  final Color color;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _QuizCard({
    required this.quiz,
    required this.color,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 8,
              offset: const Offset(0, 3))
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(Icons.quiz_rounded, color: color, size: 22),
        ),
        title: Text(
          quiz.title,
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (quiz.description.isNotEmpty)
              Text(
                quiz.description,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            const SizedBox(height: 4),
            Row(
              children: [
                _Chip(quiz.isPaid ? '₹${quiz.price.toStringAsFixed(0)}' : 'FREE',
                    quiz.isPaid ? Colors.green : Colors.grey),
                const SizedBox(width: 6),
                if (quiz.contentUrl != null && quiz.contentUrl!.isNotEmpty)
                  _Chip('PDF linked', Colors.red.shade400)
                else
                  const _Chip('No PDF', Colors.orange),
              ],
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
                icon: Icon(Icons.edit_rounded,
                    size: 18, color: theme.colorScheme.primary),
                onPressed: onEdit),
            IconButton(
                icon: const Icon(Icons.delete_rounded,
                    size: 18, color: Colors.red),
                onPressed: onDelete),
          ],
        ),
      ),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────
class _EmptyState extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onAdd;

  const _EmptyState(
      {required this.label, required this.color, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.quiz_outlined, size: 56, color: color),
          ),
          const SizedBox(height: 20),
          Text('No $label Quizzes Yet',
              style:
                  theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text('Add quiz/mock tests for $label students',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: onAdd,
            style: FilledButton.styleFrom(backgroundColor: color),
            icon: const Icon(Icons.add),
            label: const Text('Add Quiz'),
          ),
        ],
      ),
    );
  }
}

// ── Quiz form sheet ───────────────────────────────────────────────────────────
class _QuizFormSheet extends ConsumerStatefulWidget {
  final CourseModel? existing;
  final String categoryKey;
  final String categoryLabel;
  final Color categoryColor;
  final FirestoreService firestore;
  final WidgetRef ref;

  const _QuizFormSheet({
    required this.existing,
    required this.categoryKey,
    required this.categoryLabel,
    required this.categoryColor,
    required this.firestore,
    required this.ref,
  });

  @override
  ConsumerState<_QuizFormSheet> createState() => _QuizFormSheetState();
}

class _QuizFormSheetState extends ConsumerState<_QuizFormSheet> {
  late TextEditingController _idC;
  late TextEditingController _titleC;
  late TextEditingController _descC;
  late TextEditingController _urlC;
  int? _priceTier; // selected tier amount (₹); null = none chosen
  late bool _isPaid;
  bool _isLoading = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _idC    = TextEditingController(text: e?.id ?? '');
    _titleC = TextEditingController(text: e?.title ?? '');
    _descC  = TextEditingController(text: e?.description ?? '');
    _urlC   = TextEditingController(text: e?.contentUrl ?? '');
    // Snap any existing price to a known tier (null if it doesn't match one).
    _priceTier = (e != null && e.price > 0) ? tierForAmount(e.price)?.amount : null;
    _isPaid = e?.isPaid ?? false;
  }

  @override
  void dispose() {
    _idC.dispose(); _titleC.dispose(); _descC.dispose();
    _urlC.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final id = _isEdit ? widget.existing!.id : _idC.text.trim();
    if (id.isEmpty || _titleC.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('ID and Title are required'),
            backgroundColor: Colors.red),
      );
      return;
    }
    if (_isPaid && _priceTier == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Choose a price tier for a paid item'),
            backgroundColor: Colors.red),
      );
      return;
    }
    setState(() => _isLoading = true);
    final model = CourseModel(
      id: id,
      title: _titleC.text.trim(),
      description: _descC.text.trim(),
      type: 'test',
      isPaid: _isPaid,
      price: (_priceTier ?? 0).toDouble(),
      contentUrl: _urlC.text.trim().isEmpty ? null : _urlC.text.trim(),
      category: widget.categoryKey,
    );
    try {
      if (_isEdit) {
        await widget.firestore.updateCourse(model);
      } else {
        await widget.firestore.addCourse(model);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = widget.categoryColor;

    return Container(
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Handle
            Center(
              child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.quiz_rounded, color: color),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isEdit ? 'Edit Quiz' : 'Add Quiz',
                        style: theme.textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        widget.categoryLabel,
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: color, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // ID
            if (!_isEdit) ...[
              _Field(controller: _idC, label: 'Quiz ID', hint: 'e.g. rrb_ntpc_mock_01', icon: Icons.tag_rounded),
              const SizedBox(height: 14),
            ],

            // Title
            _Field(controller: _titleC, label: 'Title', hint: 'e.g. RRB NTPC Mock Test 1', icon: Icons.title_rounded),
            const SizedBox(height: 14),

            // Description
            _Field(controller: _descC, label: 'Description', hint: 'Short description', icon: Icons.description_rounded, maxLines: 2),
            const SizedBox(height: 14),

            // PDF URL (the quiz content is a PDF)
            _Field(
              controller: _urlC,
              label: 'PDF URL (quiz content)',
              hint: 'Paste PDF link — students read in-app',
              icon: Icons.picture_as_pdf_rounded,
            ),
            const SizedBox(height: 8),
            Text(
              'Students will view this PDF inside the app only — no download.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 14),

            // Paid toggle
            Row(
              children: [
                Switch(
                    value: _isPaid,
                    onChanged: (v) => setState(() => _isPaid = v),
                    activeColor: color),
                const SizedBox(width: 8),
                Text(_isPaid ? 'Paid Quiz' : 'Free Quiz',
                    style: theme.textTheme.titleSmall),
              ],
            ),
            if (_isPaid) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                value: _priceTier,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Price tier',
                  prefixIcon: Icon(Icons.currency_rupee_rounded),
                  border: OutlineInputBorder(),
                ),
                hint: const Text('Select a price'),
                items: [
                  for (final t in kPriceTiers)
                    DropdownMenuItem(value: t.amount, child: Text(t.label)),
                ],
                onChanged: (v) => setState(() => _priceTier = v),
              ),
              const SizedBox(height: 6),
              Text(
                'Prices are fixed tiers so they match Google Play Billing '
                'products. Add new tiers in billing_tiers.dart.',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: 24),

            // Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: _isLoading ? null : _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: color,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : Text(_isEdit ? 'Update' : 'Save'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

// ── Reusable form field ───────────────────────────────────────────────────────
class _Field extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final int maxLines;

  const _Field({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          maxLines: maxLines,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, size: 18),
            filled: true,
            fillColor: Theme.of(context)
                .colorScheme
                .surfaceContainerHighest
                .withValues(alpha: 0.5),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                  color: Theme.of(context).colorScheme.primary, width: 2),
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final Color color;
  const _Chip(this.label, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: color.withValues(alpha: 0.9))),
    );
  }
}
