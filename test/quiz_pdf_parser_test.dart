import 'package:flutter_test/flutter_test.dart';
import 'package:rrb_course_app/core/utils/quiz_pdf_parser.dart';

void main() {
  group('parseQuizText', () {
    test('inline options on one line', () {
      const t = '1. Capital of India? (A) Delhi (B) Mumbai (C) Kolkata '
          '(D) Chennai Ans: A\n'
          '2. 2+2=? (A) 3 (B) 4 (C) 5 (D) 6 Answer: B';
      final r = parseQuizText(t);
      expect(r.length, 2);
      expect(r[0].options, ['Delhi', 'Mumbai', 'Kolkata', 'Chennai']);
      expect(r[0].correct, 'A');
      expect(r[1].correct, 'B');
    });

    test('one marker per line', () {
      const t = '1. Capital of India?\nA) Delhi\nB) Mumbai\nC) Kolkata\n'
          'D) Chennai\nAns: A';
      final r = parseQuizText(t);
      expect(r.length, 1);
      expect(r[0].options, ['Delhi', 'Mumbai', 'Kolkata', 'Chennai']);
    });

    test('marker and content on separate lines (PDF extractor style)', () {
      // Mimics Syncfusion output: marker alone, text on the next line,
      // a trailing Note block that must not pollute option d.
      const t = '1)\nYou apply a new test to detect a virus. What percentage '
          'are false positives?\na.\n87%\nb.\n80%\nc.\n33.3%\nd.\n66.6%\n'
          'Note: this requires higher order thinking.\n'
          '2)\nWhich statistical test?\na.\nT\n-\ntest\nb.\nChi\n-\nsquared '
          'test\nc.\nWilcoxon\nd.\nAnova test';
      final r = parseQuizText(t);
      expect(r.length, 2);
      expect(r[0].options, ['87%', '80%', '33.3%', '66.6%']);
      // Note block did not leak into option d.
      expect(r[0].options[3], '66.6%');
      // Split words repaired.
      expect(r[1].options[0], 'T-test');
      expect(r[1].options[1], 'Chi-squared test');
    });

    test('stray digits/letters in prose do not start new questions', () {
      const t = '1.\nIn a population of 1000 cattle, 5 positives are found. '
          'Choose c. or d. carefully. What is the sensitivity?\n'
          'a.\n0.5%\nb.\n99.5%\nc.\n100%\nd.\nCannot be determined';
      final r = parseQuizText(t);
      expect(r.length, 1);
      expect(r[0].options.where((o) => o.isNotEmpty).length, 4);
    });
  });
}
