import 'dart:io';

import 'package:rrb_course_app/core/utils/highlighted_text.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

/// A question parsed from a question paper: stem + up to 4 options + answer.
class ParsedQuestion {
  String question;
  final List<String> options; // length 4 ('' if missing)

  /// 'A'..'D', or '' when the answer could not be detected confidently.
  String correct;

  /// Why the answer needs manual verification; null when [correct] was
  /// detected confidently.
  String? reviewReason;

  ParsedQuestion({
    required this.question,
    required this.options,
    this.correct = '',
    this.reviewReason,
  });

  bool get needsReview => reviewReason != null;
}

/// Thrown when a PDF opens fine but contains no extractable text (e.g. it is a
/// scanned image). The UI can show a more helpful message than a raw error.
class EmptyPdfTextException implements Exception {
  @override
  String toString() =>
      'No selectable text found in the PDF (it may be a scanned image).';
}

/// Extracts raw text from a PDF file (pure Dart — no native dependency).
/// Carries no highlight information; see `question_paper_import.dart` for the
/// highlight-aware reader.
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

/// Inserts a line break (not highlighted) before the index each match of
/// [pattern] yields, keeping the highlight mask aligned with the text.
HighlightedText _breakBefore(
    HighlightedText src, RegExp pattern, int Function(Match m) breakAt) {
  final out = HighlightedTextBuilder();
  var pos = 0;
  for (final m in pattern.allMatches(src.text)) {
    final at = breakAt(m);
    out.writeText(HighlightedText(
        src.text.substring(pos, at), src.highlighted.sublist(pos, at)));
    out.newline();
    pos = at;
  }
  out.writeText(HighlightedText(
      src.text.substring(pos), src.highlighted.sublist(pos)));
  return out.build();
}

/// Normalises common inline layouts into one-marker-per-line so the line-based
/// parser below can handle them. Handles e.g.
/// "1. Stem? (A) a (B) b (C) c (D) d  Ans: B" all on a single line.
HighlightedText _segmentMarkers(HighlightedText src) {
  // CRLF / CR → LF.
  final norm = HighlightedTextBuilder();
  for (var i = 0; i < src.text.length; i++) {
    final ch = src.text[i];
    if (ch == '\r') {
      if (i + 1 < src.text.length && src.text[i + 1] == '\n') continue;
      norm.newline();
    } else {
      norm.write(ch, highlighted: src.highlighted[i]);
    }
  }
  var t = norm.build();
  // Break before an option marker that appears mid-line: "… (A) …" / "… B) …"
  // / "… C. …". Requires whitespace before it so we don't split inside words.
  t = _breakBefore(t, RegExp(r'\S[ \t]+(\(?[A-Da-d][\.\)])\s'),
      (m) => m.end - 1 - m.group(1)!.length);
  // Break before an answer marker that appears mid-line: "… Ans: B".
  t = _breakBefore(
      t,
      RegExp(r'\S[ \t]+((?:ans|answer|correct)\b)', caseSensitive: false),
      (m) => m.end - m.group(1)!.length);
  return t;
}

/// A question while it is being parsed, with the character ranges of each
/// option's text so highlight coverage can be measured afterwards.
class _Draft {
  final ParsedQuestion q;
  final List<List<(int, int)>> optionRanges = List.generate(4, (_) => []);
  String? answerKey; // from an "Ans: B" line
  _Draft(this.q);
}

/// Options at least this highlighted are treated as marked; between the weak
/// and strong thresholds the mark is too faint to trust.
const _strongOption = 0.6;
const _weakOption = 0.2;

/// Heuristically parses MCQ text into questions. Designed for the common
/// "1. stem / A) opt / B) opt …" layout, with optional "Ans: B" lines.
///
/// The correct answer comes from the highlighted option when [highlighted]
/// is given (one flag per character of [raw]), else from an answer-key line.
/// When neither is conclusive the question is returned with
/// [ParsedQuestion.reviewReason] set and no answer, so the admin must pick it.
List<ParsedQuestion> parseQuizText(String raw, {List<bool>? highlighted}) {
  final src =
      HighlightedText(raw, highlighted ?? List.filled(raw.length, false));
  final seg = _segmentMarkers(src);

  // Split into trimmed lines, remembering where each starts in `seg`.
  final lines = <(String, int)>[];
  var lineStart = 0;
  for (final rawLine in seg.text.split('\n')) {
    final lead = rawLine.length - rawLine.trimLeft().length;
    final trimmed = rawLine.trim();
    if (trimmed.isNotEmpty) lines.add((trimmed, lineStart + lead));
    lineStart += rawLine.length + 1;
  }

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

  final drafts = <_Draft>[];
  _Draft? cur;
  // Where subsequent continuation lines append: -1 = stem, 0..3 = option,
  // -2 = ignore (inside a Note/explanation block).
  int target = -1;
  int nextQ = 1; // expected next question number (guards against stray digits)
  int nextOpt = 0; // expected next option index 0..3 within current question

  void flush() {
    if (cur != null) drafts.add(cur!);
    cur = null;
    target = -1;
    nextOpt = 0;
  }

  void append(String text, int start) {
    if (cur == null || target == -2) return;
    final q = cur!.q;
    if (target == -1) {
      q.question = '${q.question} $text'.trim();
    } else {
      q.options[target] = '${q.options[target]} $text'.trim();
      cur!.optionRanges[target].add((start, start + text.length));
    }
  }

  for (final (line, start) in lines) {
    // 1) New question — only if the number is the one we expect next (so that
    //    "200", "40." etc. inside prose don't start a bogus question). Allow a
    //    reset to 1 in case numbering restarts per section.
    final q = qStart.firstMatch(line);
    if (q != null) {
      final n = int.parse(q.group(1)!);
      if (n == nextQ || (n == 1 && cur != null)) {
        flush();
        cur = _Draft(ParsedQuestion(
            question: q.group(2)!.trim(), options: ['', '', '', '']));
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
        cur!.answerKey = ans.group(1)!.toUpperCase();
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
          final content = opt.group(2)!;
          cur!.q.options[idx] = content.trim();
          // Measure highlight on the option text only, not its "(B)" marker:
          // admins often highlight just the answer.
          final contentStart = start + line.length - content.length;
          cur!.optionRanges[idx].add((contentStart, start + line.length));
          target = idx;
          nextOpt = idx + 1;
          continue;
        }
      }
    }

    // 5) Continuation line for whatever we're currently filling.
    append(line, start);
  }
  flush();

  // Repair words split across lines by the extractor ("Chi - squared" →
  // "Chi-squared") and collapse runs of whitespace.
  String clean(String s) => s
      .replaceAllMapped(RegExp(r'(\w) - (\w)'), (m) => '${m[1]}-${m[2]}')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  final docHasHighlights = seg.hasHighlights;
  final result = <ParsedQuestion>[];
  for (final d in drafts) {
    final q = d.q;
    q.question = clean(q.question);
    for (var i = 0; i < q.options.length; i++) {
      q.options[i] = clean(q.options[i]);
    }
    // Keep only plausible questions (a stem + at least two options).
    if (q.question.isEmpty ||
        q.options.where((o) => o.isNotEmpty).length < 2) {
      continue;
    }
    _resolveAnswer(d, seg, docHasHighlights);
    result.add(q);
  }
  return result;
}

/// Share (0..1) of non-space characters in [ranges] that are highlighted.
double _coverage(HighlightedText t, List<(int, int)> ranges) {
  var total = 0;
  var marked = 0;
  for (final (s, e) in ranges) {
    for (var i = s; i < e && i < t.text.length; i++) {
      if (t.text[i].trim().isEmpty) continue;
      total++;
      if (t.highlighted[i]) marked++;
    }
  }
  return total == 0 ? 0 : marked / total;
}

/// Picks the answer from the highlighted option (falling back to an answer
/// key line), or records why the admin needs to verify it.
void _resolveAnswer(_Draft d, HighlightedText seg, bool docHasHighlights) {
  const letters = ['A', 'B', 'C', 'D'];
  final q = d.q;
  final strong = <String>[];
  final weak = <String>[];
  for (var i = 0; i < 4; i++) {
    if (q.options[i].isEmpty) continue;
    final c = _coverage(seg, d.optionRanges[i]);
    if (c >= _strongOption) {
      strong.add(letters[i]);
    } else if (c >= _weakOption) {
      weak.add(letters[i]);
    }
  }
  final key = d.answerKey;

  void review(String reason) {
    q.correct = '';
    q.reviewReason = reason;
  }

  if (strong.length == 1 && weak.isEmpty) {
    if (key != null && key != strong.single) {
      review('Option ${strong.single} is highlighted but the answer key says '
          '$key.');
    } else {
      q.correct = strong.single;
    }
  } else if (strong.length > 1) {
    review('Several options look highlighted (${strong.join(', ')}).');
  } else if (strong.length == 1) {
    review('Highlight is unclear between '
        '${[...strong, ...weak].join(' and ')}.');
  } else if (weak.isNotEmpty) {
    review(weak.length == 1
        ? 'Option ${weak.single} looks faintly highlighted.'
        : 'Options ${weak.join(', ')} look faintly highlighted.');
  } else if (key != null) {
    q.correct = key;
  } else if (docHasHighlights) {
    review('No highlighted option found.');
  } else {
    review('No highlighted answer or answer key found.');
  }
}
