import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:flutter/services.dart' show MissingPluginException;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart' as pdfrx;
import 'package:rrb_course_app/core/utils/docx_text_extractor.dart';
import 'package:rrb_course_app/core/utils/highlighted_text.dart';
import 'package:rrb_course_app/core/utils/quiz_pdf_parser.dart';

/// File types the question-paper importer accepts.
const kQuestionPaperExtensions = ['pdf', 'docx', 'jpg', 'jpeg', 'png', 'webp'];

/// A user-facing reason a question paper could not be read.
class QuestionImportException implements Exception {
  final String message;
  const QuestionImportException(this.message);
  @override
  String toString() => message;
}

/// Reads one or more question-paper files (PDF, Word .docx, or photos/scans),
/// in order, and parses them into questions. Yellow-highlighted options become
/// the correct answer; questions whose answer can't be detected confidently
/// come back with [ParsedQuestion.reviewReason] set.
Future<List<ParsedQuestion>> importQuestionPaper(List<String> paths) async {
  final all = HighlightedTextBuilder();
  for (final path in paths) {
    all.writeText(await _readFile(path));
    all.newline();
  }
  final text = all.build();
  return parseQuizText(text.text, highlighted: text.highlighted);
}

Future<HighlightedText> _readFile(String path) async {
  final ext = path.split('.').last.toLowerCase();
  switch (ext) {
    case 'pdf':
      return _readPdf(path);
    case 'docx':
      try {
        return extractDocxText(await File(path).readAsBytes());
      } on InvalidDocxException {
        throw const QuestionImportException(
            'This Word file could not be read. Save it again as .docx.');
      }
    case 'doc':
      throw const QuestionImportException(
          'Old Word .doc files are not supported. Open it in Word and use '
          'Save As → Word Document (.docx).');
    case 'jpg':
    case 'jpeg':
    case 'png':
    case 'webp':
      return _readImage(path);
    default:
      throw QuestionImportException('Unsupported file type: .$ext');
  }
}

// ── PDF ─────────────────────────────────────────────────────────────────────

/// Text pages: PDF text with each word checked against the rendered page for
/// yellow (covers both highlight annotations and Word's "Save as PDF"
/// highlights, which are drawn as filled boxes). Scanned pages: OCR.
Future<HighlightedText> _readPdf(String path) async {
  final pdfrx.PdfDocument doc;
  try {
    await pdfrx.pdfrxFlutterInitialize();
    doc = await pdfrx.PdfDocument.openFile(path);
  } catch (_) {
    // Renderer unavailable: fall back to plain text (no highlight detection).
    try {
      return HighlightedText.plain(await extractPdfText(File(path)));
    } on EmptyPdfTextException {
      throw const QuestionImportException(
          'This PDF has no selectable text and could not be scanned.');
    }
  }
  try {
    final out = HighlightedTextBuilder();
    for (final page in doc.pages) {
      final raw = await page.loadText();
      if (raw == null || raw.fullText.trim().isEmpty) {
        out.writeText(await _ocrPdfPage(page));
      } else {
        out.writeText(await _pdfTextWithHighlights(page, raw));
      }
      out.newline();
    }
    return out.build();
  } finally {
    await doc.dispose();
  }
}

Future<HighlightedText> _pdfTextWithHighlights(
    pdfrx.PdfPage page, pdfrx.PdfPageRawText raw) async {
  final text = raw.fullText;
  final mask = List.filled(text.length, false);
  if (raw.charRects.length != text.length) {
    return HighlightedText(text, mask);
  }

  // ~1600px on the long side is plenty to tell yellow from white.
  final scale = 1600 / max(page.width, page.height);
  final image = await page.render(
    fullWidth: page.width * scale,
    fullHeight: page.height * scale,
  );
  if (image == null) return HighlightedText(text, mask);
  try {
    final px = image.pixels; // BGRA
    final w = image.width;
    int rgbAt(int x, int y) {
      final i = (y * w + x) * 4;
      return (px[i + 2] << 16) | (px[i + 1] << 8) | px[i];
    }

    final pageSize = Size(image.width.toDouble(), image.height.toDouble());
    // Check whole words: single glyph boxes are too small to sample reliably.
    var i = 0;
    while (i < text.length) {
      if (text[i].trim().isEmpty) {
        i++;
        continue;
      }
      final start = i;
      var left = double.infinity, top = double.infinity;
      var right = -double.infinity, bottom = -double.infinity;
      while (i < text.length && text[i].trim().isNotEmpty) {
        final r = raw.charRects[i].toRect(page: page, scaledPageSize: pageSize);
        left = min(left, r.left);
        top = min(top, r.top);
        right = max(right, r.right);
        bottom = max(bottom, r.bottom);
        i++;
      }
      if (right <= left || bottom <= top) continue;
      final f = yellowFraction(rgbAt,
          imageWidth: image.width,
          imageHeight: image.height,
          left: left,
          top: top,
          right: right,
          bottom: bottom);
      if (f >= kWordHighlightThreshold) mask.fillRange(start, i, true);
    }
  } finally {
    image.dispose();
  }
  return HighlightedText(text, mask);
}

Future<HighlightedText> _ocrPdfPage(pdfrx.PdfPage page) async {
  final scale = 2400 / max(page.width, page.height);
  final image = await page.render(
    fullWidth: page.width * scale,
    fullHeight: page.height * scale,
  );
  if (image == null) return HighlightedText.plain('');
  final File file;
  try {
    final w = image.width, h = image.height;
    final bgra = image.pixels;
    final png = await Isolate.run(() => img.encodePng(img.Image.fromBytes(
          width: w,
          height: h,
          bytes: Uint8List.fromList(bgra).buffer, // pixels may be a view
          order: img.ChannelOrder.bgra,
          numChannels: 4,
        )));
    final dir = await getTemporaryDirectory();
    file = File('${dir.path}/qp_page_${page.pageNumber}_'
        '${DateTime.now().microsecondsSinceEpoch}.png');
    await file.writeAsBytes(png);
  } finally {
    image.dispose();
  }
  try {
    return await _readImage(file.path);
  } finally {
    file.delete().ignore();
  }
}

// ── Images (photos / scans) ─────────────────────────────────────────────────

/// OCRs an image with on-device ML Kit, then checks each recognised word's box
/// for yellow highlight.
Future<HighlightedText> _readImage(String path) async {
  final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  final RecognizedText result;
  try {
    result = await recognizer.processImage(InputImage.fromFilePath(path));
  } on MissingPluginException {
    throw const QuestionImportException(
        'Reading images needs the Android or iOS app.');
  } finally {
    recognizer.close();
  }

  final lines = [for (final b in result.blocks) ...b.lines];
  final elements = [for (final l in lines) ...l.elements];
  if (elements.isEmpty) return HighlightedText.plain('');

  final boxes = [
    for (final e in elements) ...[
      e.boundingBox.left,
      e.boundingBox.top,
      e.boundingBox.right,
      e.boundingBox.bottom,
    ]
  ];
  final bytes = await File(path).readAsBytes();
  final flags = await Isolate.run(() => _highlightedBoxes(bytes, boxes));
  final highlighted = <TextElement, bool>{
    for (var i = 0; i < elements.length; i++) elements[i]: flags[i],
  };

  // Rebuild reading order: group lines whose vertical centres overlap into a
  // row (options laid out side by side), rows top to bottom, left to right.
  lines.sort((a, b) =>
      a.boundingBox.center.dy.compareTo(b.boundingBox.center.dy));
  final rows = <List<TextLine>>[];
  for (final line in lines) {
    final box = line.boundingBox;
    final row = rows.isEmpty ? null : rows.last;
    if (row != null) {
      final ref = row.first.boundingBox;
      final tolerance = min(box.height, ref.height) / 2;
      if ((box.center.dy - ref.center.dy).abs() <= tolerance) {
        row.add(line);
        continue;
      }
    }
    rows.add([line]);
  }

  final out = HighlightedTextBuilder();
  for (final row in rows) {
    row.sort((a, b) => a.boundingBox.left.compareTo(b.boundingBox.left));
    for (final line in row) {
      for (final e in line.elements) {
        out.write(e.text, highlighted: highlighted[e] ?? false);
        out.write(' ');
      }
    }
    out.newline();
  }
  return out.build();
}

/// Runs in an isolate: decodes the image and returns, for each box (flattened
/// `left, top, right, bottom`), whether it is yellow-highlighted.
List<bool> _highlightedBoxes(Uint8List bytes, List<double> boxes) {
  final decoded = img.decodeImage(bytes);
  final count = boxes.length ~/ 4;
  if (decoded == null) return List.filled(count, false);

  // ML Kit reports boxes in the upright (EXIF-rotated) image; use that
  // orientation unless the boxes only fit the raw one.
  var image = img.bakeOrientation(decoded);
  var maxRight = 0.0, maxBottom = 0.0;
  for (var i = 0; i < count; i++) {
    maxRight = max(maxRight, boxes[i * 4 + 2]);
    maxBottom = max(maxBottom, boxes[i * 4 + 3]);
  }
  bool fits(img.Image im) =>
      maxRight <= im.width + 2 && maxBottom <= im.height + 2;
  if (!fits(image) && fits(decoded)) image = decoded;

  int rgbAt(int x, int y) {
    final p = image.getPixel(x, y);
    return (p.r.toInt() << 16) | (p.g.toInt() << 8) | p.b.toInt();
  }

  return [
    for (var i = 0; i < count; i++)
      yellowFraction(rgbAt,
              imageWidth: image.width,
              imageHeight: image.height,
              left: boxes[i * 4],
              top: boxes[i * 4 + 1],
              right: boxes[i * 4 + 2],
              bottom: boxes[i * 4 + 3]) >=
          kWordHighlightThreshold,
  ];
}
