import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rrb_course_app/core/di/providers.dart';
import 'package:rrb_course_app/core/models/quiz_model.dart';
import 'package:rrb_course_app/core/utils/quiz_pdf_parser.dart';

/// Editable question backed by text controllers (so the admin can fix anything
/// the PDF parser got wrong).
class _EditableQuestion {
  final TextEditingController question;
  final List<TextEditingController> options; // 4
  int correct; // 0..3

  _EditableQuestion({String text = '', List<String>? opts, this.correct = 0})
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

  final List<_EditableQuestion> _questions = [];
  bool _parsing = false;
  bool _saving = false;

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

  Future<void> _importFromPdf() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (result == null || result.files.single.path == null) return;
    setState(() => _parsing = true);
    try {
      final text = await extractPdfText(File(result.files.single.path!));
      final parsed = parseQuizText(text);
      if (parsed.isEmpty) {
        _snack('No questions detected in the PDF. Make sure questions are '
            'numbered (1. …) with options A) B) C) D). You can also add them '
            'manually below.');
      } else {
        setState(() {
          for (final p in parsed) {
            _questions.add(_EditableQuestion(
              text: p.question,
              opts: p.options,
              correct: (p.correct.codeUnitAt(0) - 65).clamp(0, 3),
            ));
          }
        });
        _snack('Imported ${parsed.length} question(s). Review and fix below.');
      }
    } on EmptyPdfTextException {
      _snack('This PDF has no selectable text (likely a scanned image). '
          'Use a text-based PDF, or add questions manually below.');
    } catch (e) {
      _snack('Could not read PDF: $e');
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

    const letters = ['A', 'B', 'C', 'D'];
    final models = <QuestionModel>[];
    for (final eq in _questions) {
      final qText = eq.question.text.trim();
      final opts = eq.options.map((c) => c.text.trim()).toList();
      if (qText.isEmpty || opts.where((o) => o.isNotEmpty).length < 2) continue;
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
            questions: models,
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
              onSelectionChanged: (s) => setState(() => _category = s.first),
            ),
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
            const SizedBox(height: 20),

            // ── Import / add questions ─────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _parsing ? null : _importFromPdf,
                    icon: _parsing
                        ? const SizedBox(
                            height: 16,
                            width: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.picture_as_pdf),
                    label: Text(_parsing ? 'Reading…' : 'Import from PDF'),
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
              '${_questions.length} question(s). Tap an option\'s circle to mark it correct.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),

            ..._questions.asMap().entries.map((e) {
              return _QuestionEditor(
                index: e.key,
                data: e.value,
                onRemove: () => _removeQuestion(e.key),
                onCorrectChanged: (c) =>
                    setState(() => e.value.correct = c),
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
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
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
