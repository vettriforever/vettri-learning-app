import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:rrb_course_app/core/utils/highlighted_text.dart';
import 'package:xml/xml.dart';

const _w = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';

/// Thrown when a file is not a readable .docx (e.g. an old binary .doc).
class InvalidDocxException implements Exception {
  @override
  String toString() => 'Not a valid Word (.docx) file.';
}

/// Extracts the text of a Word .docx (pure Dart), one line per paragraph or
/// table cell, flagging characters marked with a yellow highlight or yellow
/// shading (run, paragraph or table-cell level).
///
/// Auto-numbered lists ("1.", "a)") are not stored as text in Word, so their
/// markers are rebuilt from numbering.xml for the parser to find.
HighlightedText extractDocxText(Uint8List bytes) {
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw InvalidDocxException();
  }
  XmlDocument? readXml(String name) {
    final f = archive.findFile(name);
    if (f == null) return null;
    return XmlDocument.parse(utf8.decode(f.content as List<int>));
  }

  final document = readXml('word/document.xml');
  if (document == null) throw InvalidDocxException();
  final numbering = _Numbering(readXml('word/numbering.xml'));

  final out = HighlightedTextBuilder();
  final body = document.rootElement.childElements
      .where((e) => _is(e, 'body'))
      .firstOrNull;
  if (body != null) _walkBlocks(body, out, numbering, cellHighlighted: false);
  return out.build();
}

bool _is(XmlElement e, String local) =>
    e.name.local == local && e.name.namespaceUri == _w;

XmlElement? _child(XmlElement? e, String local) =>
    e?.childElements.where((c) => _is(c, local)).firstOrNull;

String? _val(XmlElement? e) => e?.getAttribute('val', namespace: _w);

/// Whether a `w:shd` element fills with a yellow colour.
bool _yellowShading(XmlElement? shd) {
  final fill = shd?.getAttribute('fill', namespace: _w);
  if (fill == null || fill.length != 6) return false;
  final rgb = int.tryParse(fill, radix: 16);
  if (rgb == null) return false;
  return isHighlightYellow((rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF);
}

/// Walks block-level content (body, table cells, content controls), emitting
/// one line per paragraph.
void _walkBlocks(XmlElement parent, HighlightedTextBuilder out,
    _Numbering numbering,
    {required bool cellHighlighted}) {
  for (final e in parent.childElements) {
    if (_is(e, 'p')) {
      _writeParagraph(e, out, numbering, cellHighlighted: cellHighlighted);
    } else if (_is(e, 'tc')) {
      final shaded = _yellowShading(_child(_child(e, 'tcPr'), 'shd'));
      _walkBlocks(e, out, numbering, cellHighlighted: shaded);
    } else if (_is(e, 'tbl') ||
        _is(e, 'tr') ||
        _is(e, 'sdt') ||
        _is(e, 'sdtContent') ||
        _is(e, 'customXml')) {
      _walkBlocks(e, out, numbering, cellHighlighted: cellHighlighted);
    }
  }
}

void _writeParagraph(XmlElement p, HighlightedTextBuilder out,
    _Numbering numbering,
    {required bool cellHighlighted}) {
  final pPr = _child(p, 'pPr');
  final numPr = _child(pPr, 'numPr');
  if (numPr != null) {
    final numId = _val(_child(numPr, 'numId'));
    final ilvl = int.tryParse(_val(_child(numPr, 'ilvl')) ?? '0') ?? 0;
    final prefix = numId == null ? '' : numbering.next(numId, ilvl);
    if (prefix.isNotEmpty) out.write('$prefix ');
  }
  final paraHighlighted = cellHighlighted || _yellowShading(_child(pPr, 'shd'));
  _writeInline(p, out, paraHighlighted);
  out.newline();
}

/// Writes the runs under [e], descending through hyperlinks, insertions,
/// fields etc. but skipping deleted text and nested paragraphs (text boxes).
void _writeInline(XmlElement e, HighlightedTextBuilder out, bool paraHl) {
  for (final c in e.childElements) {
    if (_is(c, 'r')) {
      _writeRun(c, out, paraHl);
    } else if (_is(c, 'pPr') ||
        _is(c, 'p') ||
        _is(c, 'del') ||
        _is(c, 'moveFrom')) {
      continue;
    } else {
      _writeInline(c, out, paraHl);
    }
  }
}

void _writeRun(XmlElement r, HighlightedTextBuilder out, bool paraHl) {
  final rPr = _child(r, 'rPr');
  final hl = _val(_child(rPr, 'highlight'));
  final highlighted = paraHl ||
      hl == 'yellow' ||
      hl == 'darkYellow' ||
      _yellowShading(_child(rPr, 'shd'));
  for (final c in r.childElements) {
    if (_is(c, 't')) {
      out.write(c.innerText, highlighted: highlighted);
    } else if (_is(c, 'tab')) {
      out.write('\t', highlighted: highlighted);
    } else if (_is(c, 'br') || _is(c, 'cr')) {
      out.newline();
    } else if (_is(c, 'noBreakHyphen')) {
      out.write('-', highlighted: highlighted);
    }
  }
}

/// Level definition from numbering.xml.
class _Level {
  final String format; // decimal, upperLetter, lowerLetter, bullet, …
  final String text; // e.g. "%1." or "(%2)"
  final int start;
  const _Level(this.format, this.text, this.start);
}

/// Resolves list numbering so auto-numbered markers can be rebuilt as text.
class _Numbering {
  final _abstractLevels = <String, Map<int, _Level>>{};
  final _numToAbstract = <String, String>{};
  final _startOverrides = <String, Map<int, int>>{};
  final _counters = <String, List<int?>>{};

  _Numbering(XmlDocument? doc) {
    if (doc == null) return;
    for (final e in doc.rootElement.childElements) {
      if (_is(e, 'abstractNum')) {
        final id = e.getAttribute('abstractNumId', namespace: _w);
        if (id == null) continue;
        final levels = <int, _Level>{};
        for (final lvl in e.childElements.where((c) => _is(c, 'lvl'))) {
          final i = int.tryParse(lvl.getAttribute('ilvl', namespace: _w) ?? '');
          if (i == null) continue;
          levels[i] = _Level(
            _val(_child(lvl, 'numFmt')) ?? 'decimal',
            _val(_child(lvl, 'lvlText')) ?? '',
            int.tryParse(_val(_child(lvl, 'start')) ?? '1') ?? 1,
          );
        }
        _abstractLevels[id] = levels;
      } else if (_is(e, 'num')) {
        final numId = e.getAttribute('numId', namespace: _w);
        final abs = _val(_child(e, 'abstractNumId'));
        if (numId == null || abs == null) continue;
        _numToAbstract[numId] = abs;
        for (final o in e.childElements.where((c) => _is(c, 'lvlOverride'))) {
          final i = int.tryParse(o.getAttribute('ilvl', namespace: _w) ?? '');
          final s = int.tryParse(_val(_child(o, 'startOverride')) ?? '');
          if (i != null && s != null) {
            (_startOverrides[numId] ??= {})[i] = s;
          }
        }
      }
    }
  }

  /// Advances the counter for ([numId], [ilvl]) and returns its marker text,
  /// e.g. "3." or "(b)"; '' for bullets or unknown lists.
  String next(String numId, int ilvl) {
    final abs = _numToAbstract[numId];
    final levels = abs == null ? null : _abstractLevels[abs];
    final level = levels?[ilvl];
    if (levels == null || level == null) return '';
    if (level.format == 'bullet' || level.format == 'none') return '';

    // Like Word: lists sharing an abstract definition continue each other's
    // numbering unless this instance restarts it with a start override.
    final key = _startOverrides.containsKey(numId) ? 'n$numId' : 'a$abs';
    final counters = _counters[key] ??= List<int?>.filled(9, null);
    int startOf(int i) =>
        _startOverrides[numId]?[i] ?? levels[i]?.start ?? 1;
    counters[ilvl] = counters[ilvl] == null ? startOf(ilvl) : counters[ilvl]! + 1;
    for (var i = ilvl + 1; i < counters.length; i++) {
      counters[i] = null;
    }

    return level.text.replaceAllMapped(RegExp(r'%([1-9])'), (m) {
      final i = int.parse(m.group(1)!) - 1;
      final n = counters[i] ?? startOf(i);
      return _format(n, levels[i]?.format ?? 'decimal');
    });
  }

  static String _format(int n, String format) {
    switch (format) {
      case 'upperLetter':
        return _letters(n);
      case 'lowerLetter':
        return _letters(n).toLowerCase();
      case 'upperRoman':
        return _roman(n);
      case 'lowerRoman':
        return _roman(n).toLowerCase();
      default:
        return '$n';
    }
  }

  // Word letter numbering: A..Z, then AA..ZZ, AAA..
  static String _letters(int n) {
    if (n < 1) return '$n';
    final ch = String.fromCharCode(65 + (n - 1) % 26);
    return ch * ((n - 1) ~/ 26 + 1);
  }

  static String _roman(int n) {
    if (n < 1) return '$n';
    const values = [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1];
    const symbols = [
      'M', 'CM', 'D', 'CD', 'C', 'XC', 'L', 'XL', 'X', 'IX', 'V', 'IV', 'I'
    ];
    final sb = StringBuffer();
    for (var i = 0; i < values.length; i++) {
      while (n >= values[i]) {
        sb.write(symbols[i]);
        n -= values[i];
      }
    }
    return sb.toString();
  }
}
