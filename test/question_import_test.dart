import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rrb_course_app/core/utils/docx_text_extractor.dart';
import 'package:rrb_course_app/core/utils/highlighted_text.dart';
import 'package:rrb_course_app/core/utils/quiz_pdf_parser.dart';

/// Builds text from segments; `[[...]]` marks a highlighted run.
HighlightedText marked(String s) {
  final b = HighlightedTextBuilder();
  final re = RegExp(r'\[\[(.*?)\]\]', dotAll: true);
  var pos = 0;
  for (final m in re.allMatches(s)) {
    b.write(s.substring(pos, m.start));
    b.write(m.group(1)!, highlighted: true);
    pos = m.end;
  }
  b.write(s.substring(pos));
  return b.build();
}

List<ParsedQuestion> parse(HighlightedText t) =>
    parseQuizText(t.text, highlighted: t.highlighted);

Uint8List docx(String bodyXml, {String? numberingXml}) {
  const ns = 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"';
  final archive = Archive();
  void add(String name, String content) {
    final data = utf8.encode(content);
    archive.addFile(ArchiveFile(name, data.length, data));
  }

  add('word/document.xml', '<w:document $ns><w:body>$bodyXml</w:body></w:document>');
  if (numberingXml != null) {
    add('word/numbering.xml', '<w:numbering $ns>$numberingXml</w:numbering>');
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

String p(String runs, {String pPr = ''}) => '<w:p>$pPr$runs</w:p>';
String r(String text, {bool yellow = false}) => '<w:r>'
    '${yellow ? '<w:rPr><w:highlight w:val="yellow"/></w:rPr>' : ''}'
    '<w:t xml:space="preserve">$text</w:t></w:r>';

void main() {
  group('highlight answer detection', () {
    test('one highlighted option becomes the answer', () {
      final q = parse(marked('1. Capital of India?\nA) Mumbai\nB) [[Delhi]]\n'
          'C) Kolkata\nD) Chennai'));
      expect(q.single.correct, 'B');
      expect(q.single.needsReview, isFalse);
    });

    test('inline options: only the option text is highlighted', () {
      final q = parse(marked(
          '1. 2+2=? (A) 3 (B) 5 (C) [[4]] (D) 6\n2. 3+3=? (A) [[6]] (B) 7 (C) 8 (D) 9'));
      expect(q.map((e) => e.correct), ['C', 'A']);
      expect(q.map((e) => e.options), [
        ['3', '5', '4', '6'],
        ['6', '7', '8', '9'],
      ]);
    });

    test('highlighted marker and text across a wrapped option', () {
      final q = parse(marked('1. Longest river?\n[[a) The river\nNile]]\n'
          'b) Amazon\nc) Ganga\nd) Yangtze'));
      expect(q.single.correct, 'A');
      expect(q.single.options[0], 'The river Nile');
    });

    test('question without highlight in a highlighted paper is flagged', () {
      final q = parse(marked('1. Q one?\nA) x\nB) [[y]]\nC) z\nD) w\n'
          '2. Q two?\nA) x\nB) y\nC) z\nD) w'));
      expect(q[0].correct, 'B');
      expect(q[1].correct, '');
      expect(q[1].reviewReason, 'No highlighted option found.');
    });

    test('two highlighted options are flagged', () {
      final q = parse(
          marked('1. Q?\nA) [[x]]\nB) y\nC) [[z]]\nD) w'));
      expect(q.single.correct, '');
      expect(q.single.reviewReason, contains('A, C'));
    });

    test('partly highlighted option is flagged as faint', () {
      final q = parse(marked('1. Q?\nA) x\nB) [[Rabindra]]nath Tagore\n'
          'C) z\nD) w'));
      expect(q.single.correct, '');
      expect(q.single.reviewReason, contains('faintly'));
    });

    test('highlight disagreeing with the answer key is flagged', () {
      final q = parse(marked('1. Q?\nA) x\nB) [[y]]\nC) z\nD) w\nAns: C'));
      expect(q.single.correct, '');
      expect(q.single.reviewReason, contains('answer key says C'));
    });

    test('answer key is used when the paper has no highlights', () {
      final q = parseQuizText('1. Q?\nA) x\nB) y\nC) z\nD) w\nAns: D');
      expect(q.single.correct, 'D');
      expect(q.single.needsReview, isFalse);
    });

    test('no highlight and no key is flagged, not defaulted to A', () {
      final q = parseQuizText('1. Q?\nA) x\nB) y\nC) z\nD) w');
      expect(q.single.correct, '');
      expect(q.single.needsReview, isTrue);
    });

    test('CRLF line endings keep the mask aligned', () {
      final q = parse(marked('1. Q?\r\nA) x\r\nB) y\r\nC) [[z]]\r\nD) w'));
      expect(q.single.correct, 'C');
    });
  });

  group('isHighlightYellow', () {
    test('accepts highlighter yellows', () {
      expect(isHighlightYellow(255, 255, 0), isTrue);
      expect(isHighlightYellow(250, 238, 95), isTrue); // photographed
      expect(isHighlightYellow(255, 255, 153), isTrue); // light yellow
    });
    test('rejects paper, ink, and other colours', () {
      expect(isHighlightYellow(255, 255, 255), isFalse);
      expect(isHighlightYellow(245, 236, 212), isFalse); // cream paper
      expect(isHighlightYellow(20, 20, 20), isFalse);
      expect(isHighlightYellow(255, 165, 0), isFalse); // orange
      expect(isHighlightYellow(0, 255, 0), isFalse); // green
    });
  });

  group('extractDocxText', () {
    test('yellow-highlighted run marks the answer', () {
      final t = extractDocxText(docx([
        p(r('1. Capital of India?')),
        p(r('A) Mumbai')),
        p(r('B) ') + r('Delhi', yellow: true)),
        p(r('C) Kolkata')),
        p(r('D) Chennai')),
      ].join()));
      final q = parse(t);
      expect(q.single.options, ['Mumbai', 'Delhi', 'Kolkata', 'Chennai']);
      expect(q.single.correct, 'B');
    });

    test('other highlight colours are ignored', () {
      final t = extractDocxText(docx(p(
          '<w:r><w:rPr><w:highlight w:val="green"/></w:rPr><w:t>x</w:t></w:r>')));
      expect(t.hasHighlights, isFalse);
    });

    test('yellow shading (run and table cell) counts as highlight', () {
      final shadedRun = p('<w:r><w:rPr><w:shd w:val="clear" w:fill="FFFF00"/>'
          '</w:rPr><w:t>run</w:t></w:r>');
      final t = extractDocxText(docx('$shadedRun'
          '<w:tbl><w:tr><w:tc><w:tcPr><w:shd w:fill="FFFF00"/></w:tcPr>'
          '${p(r('cell'))}</w:tc></w:tr></w:tbl>'));
      expect(t.text, 'run\ncell\n');
      expect(t.highlighted.where((h) => h).length, 'runcell'.length);
    });

    test('auto-numbered questions and lettered options are rebuilt', () {
      const numbering = '''
<w:abstractNum w:abstractNumId="0">
  <w:lvl w:ilvl="0"><w:start w:val="1"/><w:numFmt w:val="decimal"/><w:lvlText w:val="%1."/></w:lvl>
  <w:lvl w:ilvl="1"><w:start w:val="1"/><w:numFmt w:val="upperLetter"/><w:lvlText w:val="(%2)"/></w:lvl>
</w:abstractNum>
<w:num w:numId="1"><w:abstractNumId w:val="0"/></w:num>''';
      String item(int lvl, String runs) => p(runs,
          pPr: '<w:pPr><w:numPr><w:ilvl w:val="$lvl"/><w:numId w:val="1"/>'
              '</w:numPr></w:pPr>');
      final t = extractDocxText(docx([
        item(0, r('First?')),
        item(1, r('a1')),
        item(1, r('b1', yellow: true)),
        item(1, r('c1')),
        item(1, r('d1')),
        item(0, r('Second?')),
        item(1, r('a2', yellow: true)),
        item(1, r('b2')),
        item(1, r('c2')),
        item(1, r('d2')),
      ].join(), numberingXml: numbering));
      expect(t.text, startsWith('1. First?\n(A) a1\n(B) b1\n'));
      expect(t.text, contains('2. Second?\n(A) a2\n'));
      final q = parse(t);
      expect(q.map((e) => e.correct), ['B', 'A']);
    });

    test('deleted tracked changes are skipped', () {
      final t = extractDocxText(docx(p(
          '${r('kept')}<w:del><w:r><w:delText>gone</w:delText></w:r></w:del>')));
      expect(t.text, 'kept\n');
    });

    test('non-docx bytes throw InvalidDocxException', () {
      expect(() => extractDocxText(Uint8List.fromList([1, 2, 3])),
          throwsA(isA<InvalidDocxException>()));
    });
  });
}
