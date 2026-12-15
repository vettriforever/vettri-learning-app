import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:rrb_course_app/core/di/providers.dart';
import 'package:rrb_course_app/core/models/course_model.dart';
import 'package:rrb_course_app/core/models/quiz_model.dart';
import 'package:rrb_course_app/core/services/firestore_service.dart';
import 'package:rrb_course_app/core/services/storage_service.dart';
import 'package:rrb_course_app/features/admin/widgets/play_price_picker.dart';
import 'package:rrb_course_app/features/admin/widgets/quiz_pricing_dialog.dart';

// ── Category definitions ──────────────────────────────────────────────────────
class _Category {
  final String key;
  final String label;
  final IconData icon;
  final Color color;
  const _Category(this.key, this.label, this.icon, this.color);
}

const _categories = [
  _Category('rrb',             'RRB',             Icons.train_rounded,    Color(0xFF2E7D32)),
  _Category('ssc',             'SSC',             Icons.school_rounded,   Color(0xFF1565C0)),
  _Category('general_science', 'General Science', Icons.science_rounded,  Color(0xFF6A1B9A)),
];

// ── Content section ───────────────────────────────────────────────────────────
class _Section {
  final String label;
  final IconData icon;
  final Color color;
  /// filter function — (type, isPaid) → bool
  final bool Function(String type, bool isPaid) matches;
  /// default type and isPaid when creating from this section
  final String defaultType;
  final bool defaultIsPaid;
  const _Section(this.label, this.icon, this.color, this.matches,
      this.defaultType, this.defaultIsPaid);
}

const _sections = [
  _Section('Mock Tests',    Icons.quiz_rounded,        Color(0xFF9C27B0),
      _isMockTest,  'test',  false),
  _Section('Paid Courses',  Icons.paid_rounded,        Color(0xFF4CAF50),
      _isPaidCourse, 'pdf',  true),
  _Section('Free Courses',  Icons.menu_book_rounded,   Color(0xFF2196F3),
      _isFreeCourse, 'pdf',  false),
];

bool _isMockTest(String type, bool isPaid)   => type == 'test';
bool _isPaidCourse(String type, bool isPaid) => type != 'test' && isPaid;
bool _isFreeCourse(String type, bool isPaid) => type != 'test' && !isPaid;

// ── Screen ─────────────────────────────────────────────────────────────────────
class ManageMaterialsScreen extends ConsumerStatefulWidget {
  const ManageMaterialsScreen({super.key});

  @override
  ConsumerState<ManageMaterialsScreen> createState() =>
      _ManageMaterialsScreenState();
}

class _ManageMaterialsScreenState extends ConsumerState<ManageMaterialsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _categories.length, vsync: this);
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
        title: const Text('Upload Materials'),
        bottom: TabBar(
          controller: _tabController,
          tabs: _categories
              .map((c) => Tab(icon: Icon(c.icon, size: 20), text: c.label))
              .toList(),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: _categories
            .map((cat) => _CategoryTabView(
                  category: cat,
                  firestore: firestore,
                  ref: ref,
                ))
            .toList(),
      ),
    );
  }
}

// ── Per-category tab ──────────────────────────────────────────────────────────
class _CategoryTabView extends StatelessWidget {
  final _Category category;
  final FirestoreService firestore;
  final WidgetRef ref;

  const _CategoryTabView({
    required this.category,
    required this.firestore,
    required this.ref,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<CourseModel>>(
      stream: firestore.streamMaterials(category: category.key),
      builder: (context, snapshot) {
        final allItems = snapshot.data ?? [];
        final isLoading = snapshot.connectionState == ConnectionState.waiting;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: _sections.map((section) {
            // Mock tests are interactive quizzes (in the `quizzes` collection),
            // not CourseModel docs — render the dedicated quiz section, which
            // creates via the quiz builder (with Import-from-PDF) and lists the
            // quizzes for this category.
            if (section.defaultType == 'test') {
              return _QuizSectionCard(section: section, category: category);
            }
            final items = allItems
                .where((m) => section.matches(m.type, m.isPaid))
                .toList();
            return _SectionCard(
              section: section,
              items: items,
              category: category,
              isLoading: isLoading,
              firestore: firestore,
              ref: ref,
            );
          }).toList(),
        );
      },
    );
  }
}

// ── Section card (Mock Tests / Paid Courses / Free Courses) ──────────────────
class _SectionCard extends StatelessWidget {
  final _Section section;
  final List<CourseModel> items;
  final _Category category;
  final bool isLoading;
  final FirestoreService firestore;
  final WidgetRef ref;

  const _SectionCard({
    required this.section,
    required this.items,
    required this.category,
    required this.isLoading,
    required this.firestore,
    required this.ref,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 10,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: section.color.withValues(alpha: 0.1),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: section.color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(section.icon, color: section.color, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        section.label,
                        style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '${items.length} item${items.length == 1 ? '' : 's'}',
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => _showUploadForm(context, null),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add'),
                  style: FilledButton.styleFrom(
                    backgroundColor: section.color,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ],
            ),
          ),
          // Items
          if (isLoading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: Text(
                  'No ${section.label.toLowerCase()} yet. Tap Add to upload.',
                  style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.all(12),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) => _ItemTile(
                item: items[index],
                sectionColor: section.color,
                onEdit: () => _showUploadForm(context, items[index]),
                onDelete: () => _confirmDelete(context, items[index]),
              ),
            ),
        ],
      ),
    );
  }

  void _showUploadForm(BuildContext context, CourseModel? existing) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _UploadFormSheet(
        existing: existing,
        category: category,
        section: section,
        firestore: firestore,
        ref: ref,
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, CourseModel item) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete'),
        content: Text('Delete "${item.title}"? This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await firestore.deleteCourse(item.id);
      messenger.showSnackBar(SnackBar(content: Text('Deleted "${item.title}"')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(
          content: Text('Delete failed: $e'), backgroundColor: Colors.red));
    }
  }
}

// ── Mock-test section (interactive quizzes) ──────────────────────────────────
// Mock tests are real interactive quizzes stored in the `quizzes` collection —
// not CourseModel docs. "Add" opens the quiz creator (which supports
// Import-from-PDF); the list shows the quizzes for this category with delete.
class _QuizSectionCard extends ConsumerWidget {
  final _Section section;
  final _Category category;

  const _QuizSectionCard({required this.section, required this.category});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final quizService = ref.watch(quizServiceProvider);

    return StreamBuilder<List<QuizModel>>(
      stream: quizService.streamQuizzes(),
      builder: (context, snapshot) {
        final isLoading = snapshot.connectionState == ConnectionState.waiting;
        final quizzes = (snapshot.data ?? [])
            .where((q) => q.category == category.key)
            .toList();

        return Container(
          margin: const EdgeInsets.only(bottom: 20),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 10,
                  offset: const Offset(0, 4)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Section header
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: section.color.withValues(alpha: 0.1),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(16)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: section.color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child:
                          Icon(section.icon, color: section.color, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            section.label,
                            style: theme.textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            '${quizzes.length} quiz${quizzes.length == 1 ? '' : 'zes'}',
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () => context.push('/admin/quizzes/create',
                          extra: category.key),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add'),
                      style: FilledButton.styleFrom(
                        backgroundColor: section.color,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ],
                ),
              ),
              // Items
              if (isLoading)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (quizzes.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: Text(
                      'No mock tests yet. Tap Add to create one — you can import '
                      'questions from a PDF, Word file or photos.',
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant),
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(12),
                  itemCount: quizzes.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) => _QuizTile(
                    quiz: quizzes[index],
                    sectionColor: section.color,
                    onEditPricing: () =>
                        showQuizPricingDialog(context, ref, quizzes[index]),
                    onDelete: () =>
                        _confirmDeleteQuiz(context, ref, quizzes[index]),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmDeleteQuiz(
      BuildContext context, WidgetRef ref, QuizModel quiz) async {
    final messenger = ScaffoldMessenger.of(context);
    final quizService = ref.read(quizServiceProvider);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete mock test'),
        content: Text('Delete "${quiz.title}"? This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await quizService.deleteQuiz(quiz.id);
      messenger.showSnackBar(SnackBar(content: Text('Deleted "${quiz.title}"')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(
          content: Text('Delete failed: $e'), backgroundColor: Colors.red));
    }
  }
}

class _QuizTile extends StatelessWidget {
  final QuizModel quiz;
  final Color sectionColor;
  final VoidCallback onEditPricing;
  final VoidCallback onDelete;

  const _QuizTile({
    required this.quiz,
    required this.sectionColor,
    required this.onEditPricing,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(10),
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: sectionColor.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(Icons.quiz_rounded, color: sectionColor, size: 20),
        ),
        title: Text(quiz.title,
            style: theme.textTheme.bodyMedium
                ?.copyWith(fontWeight: FontWeight.w600),
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
        subtitle: Row(
          children: [
            _Chip('${quiz.totalQuestions} Qs', sectionColor),
            const SizedBox(width: 6),
            _Chip('${quiz.duration} min', Colors.blueGrey),
            const SizedBox(width: 6),
            _Chip(quiz.language == 'ta' ? 'தமிழ்' : 'EN', Colors.indigo),
            const SizedBox(width: 6),
            _Chip(quizPriceLabel(quiz),
                quiz.isPaid ? Colors.green.shade700 : Colors.grey.shade600),
          ],
        ),
        onTap: onEditPricing,
        trailing: IconButton(
          icon: const Icon(Icons.delete_rounded, size: 18, color: Colors.red),
          onPressed: onDelete,
        ),
      ),
    );
  }
}

// ── Item tile ─────────────────────────────────────────────────────────────────
class _ItemTile extends StatelessWidget {
  final CourseModel item;
  final Color sectionColor;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ItemTile({
    required this.item,
    required this.sectionColor,
    required this.onEdit,
    required this.onDelete,
  });

  IconData get _typeIcon {
    switch (item.type) {
      case 'video': return Icons.play_circle_rounded;
      case 'test':  return Icons.quiz_rounded;
      default:      return Icons.picture_as_pdf_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(10),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: sectionColor.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(_typeIcon, color: sectionColor, size: 20),
        ),
        title: Text(item.title,
            style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
        subtitle: Row(
          children: [
            _Chip(item.type.toUpperCase(), sectionColor),
            const SizedBox(width: 6),
            _Chip(
              item.isPaid ? '₹${item.price.toStringAsFixed(0)}' : 'FREE',
              item.isPaid ? Colors.green : Colors.grey,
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

// ── Upload form sheet ─────────────────────────────────────────────────────────
class _UploadFormSheet extends ConsumerStatefulWidget {
  final CourseModel? existing;
  final _Category category;
  final _Section section;
  final FirestoreService firestore;
  final WidgetRef ref;

  const _UploadFormSheet({
    required this.existing,
    required this.category,
    required this.section,
    required this.firestore,
    required this.ref,
  });

  @override
  ConsumerState<_UploadFormSheet> createState() => _UploadFormSheetState();
}

class _UploadFormSheetState extends ConsumerState<_UploadFormSheet> {
  late TextEditingController _idC;
  late TextEditingController _titleC;
  late TextEditingController _descC;
  late TextEditingController _urlC;
  int? _priceTier; // selected Play price (₹); null = none chosen
  late String _type;
  late bool _isPaid;
  bool _isLoading = false;
  String _uploadStatus = '';
  double _uploadProgress = 0; // 0.0–1.0 while a file uploads

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _idC    = TextEditingController(text: e?.id ?? '');
    _titleC = TextEditingController(text: e?.title ?? '');
    _descC  = TextEditingController(text: e?.description ?? '');
    _urlC   = TextEditingController(text: e?.contentUrl ?? '');
    _priceTier = e != null && e.price > 0 ? e.price.round() : null;
    _type   = e?.type ?? widget.section.defaultType;
    _isPaid = e?.isPaid ?? widget.section.defaultIsPaid;
  }

  @override
  void dispose() {
    _idC.dispose(); _titleC.dispose(); _descC.dispose();
    _urlC.dispose();
    super.dispose();
  }

  Future<void> _pickAndUpload() async {
    if (_type == 'test') return; // no file for quizzes

    if (_type == 'pdf') {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
      if (result == null || result.files.single.path == null) return;
      setState(() {
        _isLoading = true;
        _uploadProgress = 0;
        _uploadStatus = 'Uploading PDF… 0%';
      });
      try {
        final id = _idC.text.trim().isEmpty
            ? 'tmp_${DateTime.now().millisecondsSinceEpoch}'
            : _idC.text.trim();
        final url = await widget.ref.read(storageServiceProvider)
            .uploadPdf(id, File(result.files.single.path!),
                onProgress: _onUploadProgress('PDF'));
        _urlC.text = url;
        setState(() { _uploadProgress = 1; _uploadStatus = 'PDF uploaded!'; });
      } catch (e) {
        setState(() { _uploadStatus = 'Upload failed: $e'; });
      } finally {
        setState(() { _isLoading = false; });
      }
    } else {
      final video = await ImagePicker().pickVideo(source: ImageSource.gallery);
      if (video == null) return;
      setState(() {
        _isLoading = true;
        _uploadProgress = 0;
        _uploadStatus = 'Uploading video… 0%';
      });
      try {
        final id = _idC.text.trim().isEmpty
            ? 'tmp_${DateTime.now().millisecondsSinceEpoch}'
            : _idC.text.trim();
        final url = await widget.ref.read(storageServiceProvider)
            .uploadVideo(id, File(video.path),
                onProgress: _onUploadProgress('video'));
        _urlC.text = url;
        setState(() { _uploadProgress = 1; _uploadStatus = 'Video uploaded!'; });
      } catch (e) {
        setState(() { _uploadStatus = 'Upload failed: $e'; });
      } finally {
        setState(() { _isLoading = false; });
      }
    }
  }

  /// Builds a progress handler that updates the bar and percentage label.
  ProgressCallback _onUploadProgress(String label) {
    return (progress) {
      if (!mounted) return;
      setState(() {
        _uploadProgress = progress;
        _uploadStatus = 'Uploading $label… ${(progress * 100).toStringAsFixed(0)}%';
      });
    };
  }

  Future<void> _save() async {
    final id = _isEdit ? widget.existing!.id : _idC.text.trim();
    if (id.isEmpty || _titleC.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ID and Title are required'), backgroundColor: Colors.red),
      );
      return;
    }
    if (_isPaid && _type != 'test' && _priceTier == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a price for a paid item'), backgroundColor: Colors.red),
      );
      return;
    }
    setState(() => _isLoading = true);
    final model = CourseModel(
      id: id,
      title: _titleC.text.trim(),
      description: _descC.text.trim(),
      type: _type,
      isPaid: _isPaid,
      price: _isPaid ? (_priceTier ?? 0).toDouble() : 0,
      contentUrl: _urlC.text.trim().isEmpty ? null : _urlC.text.trim(),
      category: widget.category.key,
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
    final color = widget.section.color;

    return Container(
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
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
                  child: Icon(widget.section.icon, color: color),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isEdit ? 'Edit ${widget.section.label}' : 'Add to ${widget.section.label}',
                        style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        widget.category.label,
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: widget.category.color,
                            fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // ID (new only)
            if (!_isEdit) ...[
              _Field(controller: _idC, label: 'ID', hint: 'e.g. rrb_ntpc_mock_01', icon: Icons.tag_rounded),
              const SizedBox(height: 14),
            ],

            // Title
            _Field(controller: _titleC, label: 'Title', hint: 'Enter title', icon: Icons.title_rounded),
            const SizedBox(height: 14),

            // Description
            _Field(controller: _descC, label: 'Description', hint: 'Short description', icon: Icons.description_rounded, maxLines: 2),
            const SizedBox(height: 14),

            // Type (only if not forced by section context)
            if (widget.section.defaultType == 'test')
              // Mock test: only 'test' type
              const SizedBox.shrink()
            else ...[
              _DropdownRow(
                label: 'Type',
                value: _type == 'test' ? 'pdf' : _type,
                items: const [
                  DropdownMenuItem(value: 'pdf',   child: Text('PDF')),
                  DropdownMenuItem(value: 'video', child: Text('Video')),
                ],
                onChanged: (v) => setState(() => _type = v ?? 'pdf'),
              ),
              const SizedBox(height: 14),
            ],

            // Paid toggle (only for non-mock sections)
            if (widget.section.defaultType != 'test') ...[
              _SwitchRow(
                label: _isPaid ? 'Paid' : 'Free',
                value: _isPaid,
                color: color,
                onChanged: (v) => setState(() => _isPaid = v),
              ),
              if (_isPaid) ...[
                const SizedBox(height: 14),
                PlayPricePicker(
                  value: _priceTier,
                  onChanged: (v) => setState(() => _priceTier = v),
                ),
              ],
              const SizedBox(height: 14),
            ],

            // File / URL
            if (_type != 'test') ...[
              _UploadRow(
                type: _type,
                urlController: _urlC,
                isLoading: _isLoading,
                status: _uploadStatus,
                progress: _uploadProgress,
                onTap: _pickAndUpload,
                onRemove: () => setState(() {
                  _urlC.clear();
                  _uploadStatus = '';
                  _uploadProgress = 0;
                }),
              ),
              const SizedBox(height: 14),
            ] else ...[
              _Field(controller: _urlC, label: 'Quiz Link / ID', hint: 'Quiz content URL or ID', icon: Icons.link_rounded),
              const SizedBox(height: 14),
            ],

            // Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: _isLoading
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text(_isEdit ? 'Update' : 'Save'),
                  ),
                ),
              ],
            ),
            if (_isEdit) ...[
              const SizedBox(height: 4),
              TextButton.icon(
                onPressed: _isLoading ? null : _deleteExisting,
                icon: const Icon(Icons.delete_forever_rounded),
                label: Text('Delete this ${_type.toUpperCase()}'),
                style: TextButton.styleFrom(foregroundColor: Colors.red),
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteExisting() async {
    final item = widget.existing!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete'),
        content: Text('Delete "${item.title}"? Students will no longer see it. '
            'This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _isLoading = true);
    try {
      await widget.firestore.deleteCourse(item.id);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delete failed: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }
}

// ── Small reusable widgets ─────────────────────────────────────────────────────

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
            fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        ),
      ],
    );
  }
}

class _DropdownRow extends StatelessWidget {
  final String label;
  final String value;
  final List<DropdownMenuItem<String>> items;
  final ValueChanged<String?> onChanged;

  const _DropdownRow({required this.label, required this.value, required this.items, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          value: value,
          items: items,
          onChanged: onChanged,
          decoration: InputDecoration(
            filled: true,
            fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        ),
      ],
    );
  }
}

class _SwitchRow extends StatelessWidget {
  final String label;
  final bool value;
  final Color color;
  final ValueChanged<bool> onChanged;

  const _SwitchRow({required this.label, required this.value, required this.color, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Switch(value: value, onChanged: onChanged, activeColor: color),
        const SizedBox(width: 8),
        Text(label, style: Theme.of(context).textTheme.titleSmall),
      ],
    );
  }
}

class _UploadRow extends StatelessWidget {
  final String type;
  final TextEditingController urlController;
  final bool isLoading;
  final String status;
  final double progress; // 0.0–1.0 during upload
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _UploadRow({
    required this.type,
    required this.urlController,
    required this.isLoading,
    required this.status,
    required this.progress,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final hasUrl = urlController.text.isNotEmpty;
    final color = type == 'pdf' ? Colors.red.shade400 : Colors.blue.shade400;
    final icon = type == 'pdf' ? Icons.picture_as_pdf_rounded : Icons.video_library_rounded;
    // Show a determinate bar once bytes start moving; otherwise spin.
    final showBar = isLoading && progress > 0 && progress < 1;

    return InkWell(
      onTap: isLoading ? null : onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          border: Border.all(color: hasUrl ? Colors.green : Theme.of(context).colorScheme.outline),
          borderRadius: BorderRadius.circular(10),
          color: hasUrl ? Colors.green.withValues(alpha: 0.05) : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (isLoading)
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      value: showBar ? progress : null,
                    ),
                  )
                else
                  Icon(hasUrl ? Icons.check_circle : icon, color: hasUrl ? Colors.green : color),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    status.isNotEmpty
                        ? status
                        : hasUrl
                            ? '${type.toUpperCase()} ready'
                            : 'Tap to select ${type.toUpperCase()} file',
                    style: TextStyle(color: hasUrl ? Colors.green : Theme.of(context).colorScheme.onSurface),
                  ),
                ),
                if (isLoading && progress > 0)
                  Text(
                    '${(progress * 100).toStringAsFixed(0)}%',
                    style: TextStyle(
                        color: color, fontWeight: FontWeight.bold, fontSize: 13),
                  )
                else if (hasUrl)
                  IconButton(
                    tooltip: 'Remove ${type.toUpperCase()}',
                    onPressed: onRemove,
                    icon: const Icon(Icons.delete_outline,
                        size: 20, color: Colors.red),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            if (isLoading) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: showBar ? progress : null,
                  minHeight: 6,
                  backgroundColor: color.withValues(alpha: 0.15),
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
