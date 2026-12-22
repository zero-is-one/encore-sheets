import 'package:xml/xml.dart';

import 'docx_styles.dart';

class _Level {
  const _Level(this.format, this.text, this.start, this.para, this.run);

  /// decimal, bullet, lowerLetter, upperRoman, none…
  final String format;

  /// The label pattern: "%1.", "%1.%2)", or a bullet character.
  final String text;
  final int start;
  final ParaProps para;
  final RunProps run;
}

/// `word/numbering.xml`: list definitions, and the counters a read through
/// the document advances.
class DocxNumbering {
  DocxNumbering.parse(XmlDocument? doc) {
    final root = doc?.rootElement;
    if (root == null) return;
    final abstracts = <int, Map<int, _Level>>{};
    for (final a in xChildren(root, 'abstractNum')) {
      final id = int.tryParse(xAttr(a, 'abstractNumId') ?? '');
      if (id != null) abstracts[id] = _levels(a);
    }
    for (final n in xChildren(root, 'num')) {
      final id = int.tryParse(xAttr(n, 'numId') ?? '');
      final abstract = int.tryParse(xVal(xChild(n, 'abstractNumId')) ?? '');
      final levels = abstracts[abstract];
      if (id == null || levels == null) continue;
      final own = {...levels};
      for (final o in xChildren(n, 'lvlOverride')) {
        final i = int.tryParse(xAttr(o, 'ilvl') ?? '');
        if (i == null) continue;
        final redefined = xChild(o, 'lvl');
        if (redefined != null) own[i] = _level(redefined);
        final start = int.tryParse(xVal(xChild(o, 'startOverride')) ?? '');
        final base = own[i];
        if (start != null && base != null) {
          own[i] = _Level(base.format, base.text, start, base.para, base.run);
        }
      }
      _lists[id] = own;
    }
  }

  final _lists = <int, Map<int, _Level>>{};

  /// By list, each level's last number: null before its first item.
  final _counters = <int, List<int?>>{};

  static Map<int, _Level> _levels(XmlElement abstract) => {
    for (final l in xChildren(abstract, 'lvl'))
      ?int.tryParse(xAttr(l, 'ilvl') ?? ''): _level(l),
  };

  static _Level _level(XmlElement l) => _Level(
    xVal(xChild(l, 'numFmt')) ?? 'decimal',
    xVal(xChild(l, 'lvlText')) ?? '',
    int.tryParse(xVal(xChild(l, 'start')) ?? '') ?? 1,
    ParaProps.read(xChild(l, 'pPr')),
    RunProps.read(xChild(l, 'rPr')),
  );

  /// The next item of list [numId] at [level]: its label, and the indents
  /// and label look the list gives it. Null when there's no such list.
  ({String label, ParaProps para, RunProps run})? next(int numId, int level) {
    final levels = _lists[numId];
    final def = levels?[level];
    if (levels == null || def == null) return null;
    final counts = _counters.putIfAbsent(numId, () => List.filled(9, null));
    if (level >= counts.length) return null;
    final last = counts[level];
    counts[level] = last == null ? def.start : last + 1;
    for (var deeper = level + 1; deeper < counts.length; deeper++) {
      counts[deeper] = null;
    }
    final label = switch (def.format) {
      'bullet' => _bullet(def.text),
      'none' => '',
      _ => def.text.replaceAllMapped(RegExp(r'%(\d)'), (m) {
        final i = int.parse(m.group(1)!) - 1;
        final at = levels[i];
        if (at == null || i >= counts.length) return '';
        return formatNumber(counts[i] ?? at.start, at.format);
      }),
    };
    return (label: label, para: def.para, run: def.run);
  }
}

/// A bullet as printable text: Word's Symbol and Wingdings bullets sit in
/// the private use area.
String _bullet(String text) {
  if (text.isEmpty) return '•';
  final c = text.runes.first;
  if (c < 0xE000 || c > 0xF8FF) return text == 'o' ? '◦' : text;
  return switch (c) {
    0xF0A7 || 0xF06E => '▪',
    0xF0FC => '✓',
    0xF0D8 || 0xF0E8 => '→',
    0xF076 => '❖',
    0xF02D => '–',
    _ => '•',
  };
}

/// [n] in a Word number format (decimal for formats not covered).
String formatNumber(int n, String format) => switch (format) {
  'lowerLetter' => _letters(n),
  'upperLetter' => _letters(n).toUpperCase(),
  'lowerRoman' => _roman(n).toLowerCase(),
  'upperRoman' => _roman(n),
  'decimalZero' => n.toString().padLeft(2, '0'),
  _ => '$n',
};

/// a … z, then aa … zz (as Word counts).
String _letters(int n) {
  if (n < 1) return '$n';
  final letter = String.fromCharCode(0x61 + (n - 1) % 26);
  return letter * ((n - 1) ~/ 26 + 1);
}

String _roman(int n) {
  if (n < 1 || n > 3999) return '$n';
  const values = [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1];
  const symbols = [
    'M',
    'CM',
    'D',
    'CD',
    'C',
    'XC',
    'L',
    'XL',
    'X',
    'IX',
    'V',
    'IV',
    'I',
  ];
  final out = StringBuffer();
  var left = n;
  for (var i = 0; i < values.length; i++) {
    while (left >= values[i]) {
      out.write(symbols[i]);
      left -= values[i];
    }
  }
  return out.toString();
}
