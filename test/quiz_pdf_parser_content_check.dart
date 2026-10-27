// Ad-hoc check: parse a generated question PDF and print the result so we can
// eyeball extraction quality (mid-word splits, wrong answer keys, dropped Qs).
// Not part of the normal suite — run explicitly:
//   flutter test test/quiz_pdf_parser_content_check.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rrb_course_app/core/utils/quiz_pdf_parser.dart';

void main() {
  for (final name in const [
    'rrb_general_awareness_set1',
    'ssc_general_studies_set1',
  ]) {
    test('$name parses cleanly', () async {
      final file = File('C:\\RRB\\store_assets\\content\\$name.pdf');
      expect(file.existsSync(), isTrue, reason: 'PDF not found');

      final text = await extractPdfText(file);
      final parsed = parseQuizText(text);

      stdout.writeln('=== $name: parsed ${parsed.length} question(s) ===');
      for (var i = 0; i < parsed.length; i++) {
        final q = parsed[i];
        stdout.writeln('Q${i + 1}: ${q.question}');
        for (var j = 0; j < 4; j++) {
          final mark = String.fromCharCode(65 + j) == q.correct ? '*' : ' ';
          stdout
              .writeln('   $mark${String.fromCharCode(65 + j)}) ${q.options[j]}');
        }
      }

      expect(parsed.length, 10, reason: 'expected all 10 questions');
      for (final q in parsed) {
        expect(q.options.where((o) => o.trim().isEmpty), isEmpty,
            reason: 'empty option in: ${q.question}');
        // Options must be distinct — a duplicated option means a typo in the
        // source, and makes the question unanswerable.
        expect(q.options.toSet().length, 4,
            reason: 'duplicate option in: ${q.question}');
      }
    });
  }
}
