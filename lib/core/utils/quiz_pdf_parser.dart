import 'dart:io';

import 'package:syncfusion_flutter_pdf/pdf.dart';

/// A question parsed from a PDF: stem + up to 4 options + best-guess answer.
class ParsedQuestion {
  String question;
  final List<String> options; // length 4 ('' if missing)
  String correct; // 'A'..'D'

  ParsedQuestion({
    required this.question,
    required this.options,
    this.correct = 'A',
  });
}

/// Thrown when a PDF opens fine but contains no extractable text (e.g. it is a
/// scanned image). The UI can show a more helpful message than a raw error.
class EmptyPdfTextException implements Exception {
  @override
  String toString() =>
      'No selectable text found in the PDF (it may be a scanned image).';
}

/// Extracts raw text from a PDF file (pure Dart — no native dependency).
Future<String> extractPdfText(File file) async {
  final bytes = await file.readAsBytes();
  final document = PdfDocument(inputBytes: bytes);
  try {
    final text = PdfTextExtractor(document).extractText();
    if (text.trim().isEmpty) throw EmptyPdfTextException();
    return text;
  } finally {
    document.dispose();
  }
}

/// Normalises common inline layouts into one-marker-per-line so the line-based
/// parser below can handle them. Handles e.g.
/// "1. Stem? (A) a (B) b (C) c (D) d  Ans: B" all on a single line.
String _segmentMarkers(String text) {
  var t = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  // Break before an option marker that appears mid-line: "… (A) …" / "… B) …"
  // / "… C. …". Requires whitespace before it so we don't split inside words.
  t = t.replaceAllMapped(
    RegExp(r'\S[ \t]+(\(?[A-Da-d][\.\)])\s'),
    (m) => '${m.group(0)![0]}\n${m.group(1)} ',
  );
  // Break before an answer marker that appears mid-line: "… Ans: B".
  t = t.replaceAllMapped(
    RegExp(r'\S[ \t]+((?:ans|answer|correct)\b)', caseSensitive: false),
    (m) => '${m.group(0)![0]}\n${m.group(1)}',
  );
  return t;
}

/// Heuristically parses MCQ text into questions. Designed for the common
/// "1. stem / A) opt / B) opt …" layout, with optional "Ans: B" lines.
/// Imperfect by nature — the admin reviews/edits the result before saving.
List<ParsedQuestion> parseQuizText(String raw) {
  final text = _segmentMarkers(raw);
  final lines = text
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();

  // A marker is the leading token only; its content may be empty (PDF
  // extractors often put "1)" / "a." alone on a line, with the text following).
  final qStart =
      RegExp(r'^(?:Q\.?\s*)?(\d+)[\.\)]\s*(.*)$', caseSensitive: false);
  final optStart = RegExp(r'^\(?([A-Da-d])[\.\)]\s*(.*)$');
  final ansLine = RegExp(
      r'^(?:ans|answer|correct(?:\s*(?:ans|answer|option))?)\s*[:\-.]?\s*\(?([A-Da-d])\b',
      caseSensitive: false);
  // Explanatory blocks that must NOT be folded into the previous option/stem.
  final noteStart = RegExp(r'^(?:note|explanation|rationale|feedback)\b',
      caseSensitive: false);

  final questions = <ParsedQuestion>[];
  ParsedQuestion? cur;
  // Where subsequent continuation lines append: -1 = stem, 0..3 = option,
  // -2 = ignore (inside a Note/explanation block).
  int target = -1;
  int nextQ = 1; // expected next question number (guards against stray digits)
  int nextOpt = 0; // expected next option index 0..3 within current question

  void flush() {
    if (cur != null) questions.add(cur!);
    cur = null;
    target = -1;
    nextOpt = 0;
  }

  void append(String text) {
    if (cur == null || target == -2) return;
    if (target == -1) {
      cur!.question = '${cur!.question} $text'.trim();
    } else {
      cur!.options[target] = '${cur!.options[target]} $text'.trim();
    }
  }

  for (final line in lines) {
    // 1) New question — only if the number is the one we expect next (so that
    //    "200", "40." etc. inside prose don't start a bogus question). Allow a
    //    reset to 1 in case numbering restarts per section.
    final q = qStart.firstMatch(line);
    if (q != null) {
      final n = int.parse(q.group(1)!);
      if (n == nextQ || (n == 1 && cur != null)) {
        flush();
        cur = ParsedQuestion(
            question: q.group(2)!.trim(), options: ['', '', '', '']);
        target = -1;
        nextQ = n + 1;
        nextOpt = 0;
        continue;
      }
    }

    if (cur != null) {
      // 2) Answer key line ("Ans: B", "Correct answer: C").
      final ans = ansLine.firstMatch(line);
      if (ans != null) {
        cur!.correct = ans.group(1)!.toUpperCase();
        target = -2; // anything trailing the answer is commentary
        continue;
      }

      // 3) Note / explanation block — stop folding text into the last option.
      if (noteStart.hasMatch(line)) {
        target = -2;
        continue;
      }

      // 4) Next option in sequence (a, b, c, d). Ordering guard stops stray
      //    "c. or d." in prose from being treated as options.
      final opt = optStart.firstMatch(line);
      if (opt != null) {
        final idx = opt.group(1)!.toUpperCase().codeUnitAt(0) - 65; // 'A' = 65
        if (idx == nextOpt && idx < 4) {
          cur!.options[idx] = opt.group(2)!.trim();
          target = idx;
          nextOpt = idx + 1;
          continue;
        }
      }
    }

    // 5) Continuation line for whatever we're currently filling.
    append(line);
  }
  flush();

  // Repair words split across lines by the extractor ("Chi - squared" →
  // "Chi-squared") and collapse runs of whitespace.
  String clean(String s) => s
      .replaceAllMapped(RegExp(r'(\w) - (\w)'), (m) => '${m[1]}-${m[2]}')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  for (final q in questions) {
    q.question = clean(q.question);
    for (var i = 0; i < q.options.length; i++) {
      q.options[i] = clean(q.options[i]);
    }
  }

  // Keep only plausible questions (a stem + at least two options).
  return questions
      .where((q) =>
          q.question.isNotEmpty &&
          q.options.where((o) => o.isNotEmpty).length >= 2)
      .toList();
}
