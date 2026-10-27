import 'dart:math';

/// Text extracted from a question paper, plus a per-character flag saying
/// whether that character was highlighted (marked as the answer) in the
/// source. `highlighted.length == text.length` (UTF-16 code units).
class HighlightedText {
  final String text;
  final List<bool> highlighted;

  HighlightedText(this.text, this.highlighted)
      : assert(text.length == highlighted.length);

  /// Text with no highlight information (e.g. a plain-text source).
  HighlightedText.plain(String text)
      : this(text, List.filled(text.length, false));

  bool get hasHighlights => highlighted.contains(true);
}

/// Accumulates [HighlightedText] run by run.
class HighlightedTextBuilder {
  final _text = StringBuffer();
  final _mask = <bool>[];

  void write(String s, {bool highlighted = false}) {
    _text.write(s);
    _mask.addAll(List.filled(s.length, highlighted));
  }

  void writeText(HighlightedText t) {
    _text.write(t.text);
    _mask.addAll(t.highlighted);
  }

  void newline() => write('\n');

  HighlightedText build() => HighlightedText(_text.toString(), _mask);
}

/// Whether an RGB colour (0..255 each) reads as a yellow highlighter mark.
///
/// Accepts saturated yellows from pure #FFFF00 down to a photographed
/// highlighter stroke, but rejects off-white / cream paper (too little
/// saturation), orange and green (hue out of range), and dark pixels.
bool isHighlightYellow(int r, int g, int b) {
  final maxC = max(r, max(g, b));
  final minC = min(r, min(g, b));
  if (maxC < 140) return false;
  final delta = maxC - minC;
  if (delta / maxC < 0.35) return false;

  double hue;
  if (maxC == r) {
    hue = 60 * (((g - b) / delta) % 6);
  } else if (maxC == g) {
    hue = 60 * (((b - r) / delta) + 2);
  } else {
    hue = 60 * (((r - g) / delta) + 4);
  }
  if (hue < 0) hue += 360;
  return hue >= 40 && hue <= 72;
}

/// Fraction (0..1) of sampled pixels inside the rectangle
/// [left, top, right, bottom) that are highlight-yellow. [rgbAt] returns the
/// pixel as `0xRRGGBB`. Samples a grid instead of every pixel so large
/// rectangles stay cheap.
double yellowFraction(
  int Function(int x, int y) rgbAt, {
  required int imageWidth,
  required int imageHeight,
  required double left,
  required double top,
  required double right,
  required double bottom,
}) {
  final x0 = left.floor().clamp(0, imageWidth - 1);
  final x1 = right.ceil().clamp(0, imageWidth);
  final y0 = top.floor().clamp(0, imageHeight - 1);
  final y1 = bottom.ceil().clamp(0, imageHeight);
  if (x1 <= x0 || y1 <= y0) return 0;

  const maxSteps = 24;
  final stepX = max(1, (x1 - x0) ~/ maxSteps);
  final stepY = max(1, (y1 - y0) ~/ maxSteps);
  var total = 0;
  var yellow = 0;
  for (var y = y0; y < y1; y += stepY) {
    for (var x = x0; x < x1; x += stepX) {
      final c = rgbAt(x, y);
      total++;
      if (isHighlightYellow((c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF)) {
        yellow++;
      }
    }
  }
  return total == 0 ? 0 : yellow / total;
}

/// A word counts as highlighted when at least this share of its box is
/// yellow. Glyph ink covers part of the box, so a fully highlighted word
/// typically scores 0.5–0.8.
const kWordHighlightThreshold = 0.25;
