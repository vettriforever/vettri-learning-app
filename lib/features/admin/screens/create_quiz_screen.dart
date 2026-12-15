import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rrb_course_app/core/constants/exam_catalog.dart';
import 'package:rrb_course_app/core/di/providers.dart';
import 'package:rrb_course_app/core/models/quiz_model.dart';
import 'package:rrb_course_app/core/utils/question_paper_import.dart';
import 'package:rrb_course_app/features/admin/widgets/play_price_picker.dart';

/// Editable question backed by text controllers (so the admin can fix anything
/// the importer got wrong).
class _EditableQuestion {
  final TextEditingController question;
  final List<TextEditingController> options; // 4
  int correct; // 0..3, or -1 when not chosen yet

  /// Why the imported answer needs checking; cleared once the admin picks one.
  String? reviewReason;

  _EditableQuestion(
      {String text = '', List<String>? opts, this.correct = 0, this.reviewReason})
      : question = TextEditingController(text: text),
        options = List.generate(
            4, (i) => TextEditingController(text: (opts ?? const [])
                    .asMap()
                    .containsKey(i)
                ? opts![i]
                : ''));

  void dispose() {
    question.dispose();
    for (final o in options) {
      o.dispose();
    }
  }
}

class CreateQuizScreen extends ConsumerStatefulWidget {
  /// Optional category ('rrb' | 'ssc' | 'general_science') to pre-select when
  /// the screen is opened from a specific category context (e.g. the Materials
  /// → Mock Tests section). Falls back to 'rrb' when null/unknown.
  final String? initialCategory;

  const CreateQuizScreen({super.key, this.initialCategory});

  @override
  ConsumerState<CreateQuizScreen> createState() => _CreateQuizScreenState();
}

class _CreateQuizScreenState extends ConsumerState<CreateQuizScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleC = TextEditingController();
  final _descC = TextEditingController();
  final _durationC = TextEditingController(text: '30');
  final _marksC = TextEditingController(text: '1');

  String _category = 'rrb';
  String _subCategory = 'Subject wise Test';
  static const _genSubCategories = [
    'Subject wise Test',
    'Chapter wise Test',
    'Sectional Test',
  ];

  // SSC / RRB placement: subject tests (Maths/Reasoning × Topic wise/Full
  // Test) or a previous-year paper filed under an exam.
  String _testType = ExamCatalog.topicWise;
  String _subject = ExamCatalog.subjects.first;
  String? _exam;

  // Test language ('en' | 'ta'); admin must pick one before saving.
  String? _language;

  bool _isPaid = false;
  int? _priceTier; // selected tier amount (₹)

  final List<_EditableQuestion> _questions = [];
  bool _parsing = false;
  bool _saving = false;

  int get _needsReview => _questions.where((q) => q.correct < 0).length;

  @override
  void initState() {
    super.initState();
    const valid = {'rrb', 'ssc', 'general_science'};
    if (valid.contains(widget.initialCategory)) {
      _category = widget.initialCategory!;
    }
  }

  @override
  void dispose() {
    _titleC.dispose();
    _descC.dispose();
    _durationC.dispose();
    _marksC.dispose();
    for (final q in _questions) {
      q.dispose();
    }
    super.dispose();
  }

  /// Imports a question paper (PDF, Word .docx, or one or more photos/scans
  /// in page order). Yellow-highlighted options are preselected as correct.
  Future<void> _importQuestionPaper() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: kQuestionPaperExtensions,
      allowMultiple: true,
    );
    final paths = result?.files.map((f) => f.path).whereType<String>().toList();
    if (paths == null || paths.isEmpty) return;
    setState(() => _parsing = true);
    try {
      final parsed = await importQuestionPaper(paths);
      if (parsed.isEmpty) {
        _snack('No questions detected. Make sure questions are numbered '
            '(1. …) with options A) B) C) D). You can also add them manually '
            'below.');
      } else {
        setState(() {
          for (final p in parsed) {
            _questions.add(_EditableQuestion(
              text: p.question,
              opts: p.options,
              correct: p.correct.isEmpty ? -1 : p.correct.codeUnitAt(0) - 65,
              reviewReason: p.reviewReason,
            ));
          }
        });
        final flagged = parsed.where((p) => p.needsReview).length;
        _snack(flagged == 0
            ? 'Imported ${parsed.length} question(s) with answers detected. '
                'Review below.'
            : 'Imported ${parsed.length} question(s). $flagged need you to '
                'pick the correct answer (marked in orange).');
      }
    } on QuestionImportException catch (e) {
      _snack(e.message);
    } catch (e) {
      _snack('Could not read the question paper: $e');
    } finally {
      if (mounted) setState(() => _parsing = false);
    }
  }

  void _addBlank() {
    setState(() => _questions.add(_EditableQuestion()));
  }

  void _removeQuestion(int i) {
    setState(() {
      _questions.removeAt(i).dispose();
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final marks = int.tryParse(_marksC.text.trim()) ?? 1;

    final usesCatalog = ExamCatalog.usesCatalog(_category);
    final isPyp = usesCatalog && _testType == ExamCatalog.pyp;
    if (isPyp && !ExamCatalog.examsFor(_category).contains(_exam)) {
      _snack('Choose the exam this previous-year paper belongs to.');
      return;
    }

    if (_language == null) {
      _snack('Choose the test language (English or Tamil).');
      return;
    }

    if (_isPaid && _priceTier == null) {
      _snack('Choose a price tier for a paid mock test.');
      return;
    }

    const letters = ['A', 'B', 'C', 'D'];
    final models = <QuestionModel>[];
    final unanswered = <int>[];
    for (final (i, eq) in _questions.indexed) {
      final qText = eq.question.text.trim();
      final opts = eq.options.map((c) => c.text.trim()).toList();
      if (qText.isEmpty || opts.where((o) => o.isNotEmpty).length < 2) continue;
      if (eq.correct < 0) {
        unanswered.add(i + 1);
        continue;
      }
      models.add(QuestionModel(
        id: '',
        questionText: qText,
        optionA: opts[0],
        optionB: opts[1],
        optionC: opts[2],
        optionD: opts[3],
        correctAnswer: letters[eq.correct],
        marks: marks,
      ));
    }
    if (unanswered.isNotEmpty) {
      _snack('Pick the correct answer for '
          '${unanswered.map((n) => 'Q$n').join(', ')} before saving.');
      return;
    }
    if (models.isEmpty) {
      _snack('Add at least one complete question (stem + 2 options).');
      return;
    }

    setState(() => _saving = true);
    try {
      await ref.read(quizServiceProvider).createPdfQuiz(
            title: _titleC.text.trim(),
            description: _descC.text.trim(),
            duration: int.parse(_durationC.text.trim()),
            category: _category,
            subCategory: _category == 'general_science' ? _subCategory : '',
            subject: usesCatalog && !isPyp ? _subject : '',
            testType: usesCatalog ? _testType : '',
            exam: isPyp ? _exam! : '',
            language: _language!,
            questions: models,
            isPaid: _isPaid,
            price: (_priceTier ?? 0).toDouble(),
          );
      if (mounted) {
        _snack('Quiz created with ${models.length} question(s) ✓');
        context.pop();
      }
    } catch (e) {
      _snack('Could not save: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Create Quiz')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            TextFormField(
              controller: _titleC,
              decoration: const InputDecoration(labelText: 'Quiz title'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a title' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _descC,
              decoration:
                  const InputDecoration(labelText: 'Description (optional)'),
              maxLines: 2,
            ),
            const SizedBox(height: 16),
            Text('Category',
                style: theme.textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'rrb', label: Text('RRB')),
                ButtonSegment(value: 'ssc', label: Text('SSC')),
                ButtonSegment(
                    value: 'general_science', label: Text('Gen Sci')),
              ],
              selected: {_category},
              onSelectionChanged: (s) => setState(() {
                _category = s.first;
                _exam = null; // exam lists differ per category
              }),
            ),
            if (ExamCatalog.usesCatalog(_category)) ...[
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                      value: ExamCatalog.topicWise, label: Text('Topic wise')),
                  ButtonSegment(
                      value: ExamCatalog.fullTest, label: Text('Full Test')),
                  ButtonSegment(value: ExamCatalog.pyp, label: Text('PYP')),
                ],
                selected: {_testType},
                onSelectionChanged: (s) => setState(() => _testType = s.first),
              ),
              const SizedBox(height: 12),
              if (_testType == ExamCatalog.pyp)
                DropdownButtonFormField<String>(
                  key: ValueKey('exam-$_category'),
                  value: _exam,
                  decoration: const InputDecoration(
                      labelText: 'Exam folder (previous year paper)'),
                  items: ExamCatalog.examsFor(_category)
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (v) => setState(() => _exam = v),
                )
              else
                DropdownButtonFormField<String>(
                  value: _subject,
                  decoration: const InputDecoration(labelText: 'Subject'),
                  items: ExamCatalog.subjects
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) => setState(() => _subject = v ?? _subject),
                ),
            ],
            if (_category == 'general_science') ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _subCategory,
                decoration: const InputDecoration(labelText: 'Sub-category'),
                items: _genSubCategories
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) =>
                    setState(() => _subCategory = v ?? _subCategory),
              ),
            ],
            const SizedBox(height: 16),
            Text('Test language',
                style: theme.textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              emptySelectionAllowed: true,
              segments: kQuizLanguages.entries
                  .map((e) => ButtonSegment(value: e.key, label: Text(e.value)))
                  .toList(),
              selected: {if (_language != null) _language!},
              onSelectionChanged: (s) =>
                  setState(() => _language = s.isEmpty ? null : s.first),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _durationC,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Time (minutes)',
                      prefixIcon: Icon(Icons.timer_outlined),
                    ),
                    validator: (v) {
                      final n = int.tryParse(v?.trim() ?? '');
                      return (n == null || n <= 0) ? 'Invalid' : null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _marksC,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Marks / question',
                      prefixIcon: Icon(Icons.star_outline),
                    ),
                    validator: (v) {
                      final n = int.tryParse(v?.trim() ?? '');
                      return (n == null || n <= 0) ? 'Invalid' : null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // ── Free / paid ────────────────────────────────────────────
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_isPaid ? 'Paid mock test' : 'Free mock test'),
              subtitle: Text(_isPaid
                  ? 'Users must buy this test before taking it.'
                  : 'Any signed-in user can take this test.'),
              value: _isPaid,
              onChanged: (v) => setState(() => _isPaid = v),
            ),
            if (_isPaid)
              PlayPricePicker(
                value: _priceTier,
                onChanged: (v) => setState(() => _priceTier = v),
              ),
            const SizedBox(height: 20),

            // ── Import / add questions ─────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _parsing ? null : _importQuestionPaper,
                    icon: _parsing
                        ? const SizedBox(
                            height: 16,
                            width: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.upload_file),
                    label: Text(
                        _parsing ? 'Reading…' : 'Import question paper'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  onPressed: _addBlank,
                  icon: const Icon(Icons.add),
                  tooltip: 'Add question',
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'PDF, Word (.docx) or photos. Highlight the correct option in '
              'yellow and it is selected automatically.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 4),
            Text(
              '${_questions.length} question(s). Tap an option\'s circle to mark it correct.'
              '${_needsReview > 0 ? ' $_needsReview still need an answer.' : ''}',
              style: theme.textTheme.bodySmall?.copyWith(
                  color: _needsReview > 0
                      ? Colors.orange.shade800
                      : theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),

            ..._questions.asMap().entries.map((e) {
              return _QuestionEditor(
                index: e.key,
                data: e.value,
                onRemove: () => _removeQuestion(e.key),
                onCorrectChanged: (c) => setState(() {
                  e.value.correct = c;
                  e.value.reviewReason = null;
                }),
              );
            }),

            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16)),
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Text('Save Quiz'),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuestionEditor extends StatelessWidget {
  final int index;
  final _EditableQuestion data;
  final VoidCallback onRemove;
  final ValueChanged<int> onCorrectChanged;

  const _QuestionEditor({
    required this.index,
    required this.data,
    required this.onRemove,
    required this.onCorrectChanged,
  });

  @override
  Widget build(BuildContext context) {
    const labels = ['A', 'B', 'C', 'D'];
    final unanswered = data.correct < 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: unanswered
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Colors.orange.shade600, width: 1.5))
          : null,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Q${index + 1}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: onRemove,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            if (unanswered)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded,
                        size: 18, color: Colors.orange.shade800),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${data.reviewReason ?? 'No answer selected.'} '
                        'Select the correct option.',
                        style: TextStyle(
                            fontSize: 12, color: Colors.orange.shade900),
                      ),
                    ),
                  ],
                ),
              ),
            TextField(
              controller: data.question,
              decoration: const InputDecoration(
                  labelText: 'Question', isDense: true),
              maxLines: null,
            ),
            const SizedBox(height: 8),
            ...List.generate(4, (i) {
              return Row(
                children: [
                  Radio<int>(
                    value: i,
                    groupValue: data.correct,
                    onChanged: (v) => onCorrectChanged(v ?? 0),
                    visualDensity: VisualDensity.compact,
                  ),
                  Expanded(
                    child: TextField(
                      controller: data.options[i],
                      decoration: InputDecoration(
                        labelText: 'Option ${labels[i]}',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }
}
