import 'dart:math' as math;

import '../../../core/text_reader/text_word.dart';
import '../job/import_naming.dart';

/// A title and composer read from a page ('' : none found).
typedef PrintedNames = ({String title, String composer});

const noNames = (title: '', composer: '');

/// Below this a reader is guessing (when it says how sure it is).
const _sureEnough = 55;

/// The title and composer printed on a piece's first page, whose [words]
/// were read. [musicTop]: where its first staff starts, in page widths;
/// null when it shows none (a cover or a song sheet), and then the upper
/// half of the page, [height] page widths high, is looked at. [staffSpace]:
/// from one staff line to the next, which tells a title from the tempos and
/// remarks around the music.
///
/// The title is the largest print above the music; the composer is who it
/// says it's by, or a name at the right.
PrintedNames findNames(
  List<TextWord> words, {
  required double height,
  double? musicTop,
  double staffSpace = 0,
}) {
  final end = musicTop ?? height / 2;
  final parts = [
    for (final line in linesOf([
      for (final w in words)
        if (w.box.center.dy < end && (w.sure ?? 100) >= _sureEnough) w,
    ]))
      ..._partsOf(line),
  ];
  final title = _title([
    for (final p in parts)
      if (p.size >= 2.6 * staffSpace) p,
  ]);
  return (
    title: title.isEmpty ? '' : _tidyTitle(title.map((p) => p.text).join(' ')),
    composer: _composer([
      for (final p in parts)
        if (!title.contains(p)) p,
    ], onMusic: musicTop != null),
  );
}

/// Words that belong together on a line: a title in the middle and a name
/// at the right are two parts.
class _Part {
  _Part(this.words)
    : left = words.first.box.left,
      right = words.last.box.right,
      top = words.map((w) => w.box.top).reduce(math.min),
      bottom = words.map((w) => w.box.bottom).reduce(math.max),
      size = middleHeight(words),
      text = words.map((w) => w.text).join(' ');

  final List<TextWord> words;
  final double left;
  final double right;
  final double top;
  final double bottom;
  final double size;
  final String text;

  double get middle => (left + right) / 2;
}

List<_Part> _partsOf(List<TextWord> line) {
  final parts = <_Part>[];
  var from = 0;
  for (var i = 1; i <= line.length; i++) {
    final cut =
        i == line.length ||
        line[i].box.left - line[i - 1].box.right >
            1.6 * math.max(line[i].box.height, line[i - 1].box.height);
    if (!cut) continue;
    parts.add(_Part(line.sublist(from, i)));
    from = i;
  }
  return parts;
}

final _letter = RegExp(r'\p{L}', unicode: true);
final _notWords = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// Lines that are never a title or a composer: tempos, parts, numbers,
/// publishers.
final _neverTitle = RegExp(
  r'^(?:'
  r'(?:page|seite|no|nr|op|opus|vol|copyright|©|www|http|all rights|arr'
  r'|words|lyrics|music|musik|by|von|text|edited|from)\b'
  r'|(?:allegr\w+|andant\w+|adagio|largo|lento|presto|vivace|moderato'
  r'|maestoso|grave|larghetto|swing|slowly|fast|medium|freely)\b'
  r'|(?:piano|violin[eio]?|viola|cello|violoncell[oi]?|flute|clarinet|trumpet'
  r'|guitar|voice|organ|score|bass|drums?|horn|oboe|bassoon|trombone'
  r'|saxophone|soprano|alto|tenor)(?:\s+(?:[iv]+|\d+))?[.:]?$'
  r'|(?:.*[\s\-](?:part|stimme)|[ivxlc]+)[.:]?$'
  r')',
  caseSensitive: false,
);

/// Lines [_neverTitle] rules out by their first word that are titles all
/// the same: "No Woman No Cry" (not "No. 5" or "No IV"), "Music Box Dancer"
/// (not "Music by…" or "Words and Music").
final _titleAfterAll = RegExp(
  r'^no\b(?![.:]|\s*\d|\s+[ivxlc]+[.:]?$|$)'
  r'|^(?:words|lyrics|music|musik|text)\b(?!\s*(?:[:&+/,]|$)|.*\b(?:by|von)\b'
  r'|\s+(?:and|und)\s+(?:words|lyrics|music|musik|text)\b)',
  caseSensitive: false,
);

/// As those, but like enough to a credit, a remark or a tempo that they're
/// a title only when nothing else comes near their size: "By the Rivers of
/// Babylon", "From a Distance", "Fast Car", "Adagio for Strings", "1999", and
/// two characters of Chinese or Japanese.
final _maybeTitle = RegExp(
  r'^by\s+(?:the|a|an|my|your|our|his|her|this|that|and)\b'
  r'|^from\s+(?![\p{P}]|the\s+(?:\S+\s+)?(?:film|movie|motion|musical|opera'
  r'|ballet|play|show|album|suite)\b)'
  r'|^(?:swing|slowly|fast|medium|freely)\s+(?!(?:swing|rock|with|and|feel'
  r'|blues|shuffle|latin|jazz|waltz|ballad|bossa|tempo|beat|bright|slow)\b)\p{L}'
  r'|^(?:adagio|largo|lento|presto|grave|allegr\p{L}+|andant\p{L}+)\s+'
  r'(?:for|in|für|pour|from)\b'
  r'|^[12]\d{3}$'
  r'|^[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}'
  r'\p{Script=Hangul}]{2}$',
  caseSensitive: false,
  unicode: true,
);

bool _couldBeTitle(_Part p) {
  final text = p.text.trim();
  final letters = _letter.allMatches(text).length;
  final printed = text.replaceAll(' ', '').length;
  return letters >= 3 &&
      letters * 10 >= printed * 6 &&
      (!_neverTitle.hasMatch(text) || _titleAfterAll.hasMatch(text));
}

/// The lines of the title, top to bottom.
List<_Part> _title(List<_Part> parts) {
  final able = parts.where(_couldBeTitle).toList();
  final largest = able.fold(0.0, (s, p) => math.max(s, p.size));
  final maybe = parts.where(
    (p) => p.size > 1.25 * largest && _maybeTitle.hasMatch(p.text.trim()),
  );
  able.insertAll(0, maybe.toList());
  if (able.isEmpty) return const [];
  // The larger the likelier; in the middle helps a little, and so does
  // being higher up, between lines of about one size.
  double worth(_Part p) =>
      p.size *
      (1 - 0.35 * math.min(1, (p.middle - 0.5).abs() * 2)) *
      (1 - 0.3 * math.min(1, p.top));
  var best = able.first;
  for (final p in able) {
    if (worth(p) > worth(best) * 1.02) best = p;
  }
  bool goesOn(_Part above, _Part below) =>
      (above.size / below.size - 1).abs() < 0.18 &&
      below.top - above.bottom < 0.9 * above.size &&
      below.top > above.top &&
      ((above.middle - below.middle).abs() < 0.06 ||
          (above.left - below.left).abs() < 0.02);
  final title = [best];
  // A long title goes on over one or two more lines.
  for (var more = true; more && title.length < 3;) {
    more = false;
    for (final p in able) {
      if (title.contains(p)) continue;
      if (goesOn(title.last, p)) {
        title.add(p);
        more = true;
        break;
      }
      if (goesOn(p, title.first)) {
        title.insert(0, p);
        more = true;
        break;
      }
    }
  }
  // More words than that are a paragraph.
  final count = title.fold(0, (n, p) => n + p.words.length);
  return count > 14 ? const [] : title;
}

final _roman = RegExp(r'^[ivx]+[.:]?$', caseSensitive: false);

String _tidyTitle(String title) {
  final t = title
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'^[\s\-–—.,:;|_*~]+|[\s\-–—,:;|_*~]+$'), '')
      // One full stop at the end is the engraver's; "..." is the title's.
      .replaceAll(RegExp(r'(?<!\.)(?<!\b\p{L})\.$', unicode: true), '');
  return _calmed(t);
}

/// [s] in ordinary capitals when it's printed in nothing but capitals.
String _calmed(String s) {
  if (_letter.allMatches(s).length < 4 || s != s.toUpperCase()) return s;
  return capitalizeWords(
    s
        .split(' ')
        .map(
          (w) =>
              _roman.hasMatch(w) || _initials.hasMatch(w) ? w : w.toLowerCase(),
        )
        .join(' '),
  );
}

final _initials = RegExp(r'^(?:\p{Lu}\.-?)+$', unicode: true);

/// "Music by X", "Composed by X", "by X", "Words and Music by X".
final _by = RegExp(
  r'^(?:(?:words|lyrics|text)\s*(?:and|&|\+)\s*)?'
  r'(?:music|musik|musique|composed|composer|comp)?\s*(?:by\b|von\b|:)\s*(.+)$',
  caseSensitive: false,
);

/// Someone else's work, at the same place.
final _notComposer = RegExp(
  r'\b(?:arr|arranged|words|lyrics|text|edited|transcribed|trans|fingered'
  r'|op|no|nr|bwv|kv|copyright|for|and|the|version|edition|press|music'
  r'|publish\w*|score|part)\b'
  // Not "Ed Sheeran".
  r'|\bed(?:\.|\s+by\b)',
  caseSensitive: false,
);

final _years = RegExp(
  r'[(\[]?\s*(?:born|b\.|\*)?\s*\d{4}\s*(?:[-–—]\s*(?:\d{2,4})?)?\s*[)\]]?',
);

/// [onMusic]: the page has music on it, so what's at the right is where a
/// composer goes; on a cover or an advert it may be anything.
String _composer(List<_Part> parts, {required bool onMusic}) {
  for (final p in parts) {
    if (_by.firstMatch(p.text.trim())?[1] case final who?) {
      final name = _name(who);
      if (name.isNotEmpty) return name;
    }
  }
  if (!onMusic) return '';
  for (final p in parts) {
    if (p.right < 0.7 || p.left < 0.45) continue;
    final name = _name(p.text);
    if (name.isNotEmpty) return name;
  }
  return '';
}

/// [s] as a person's name, without years; '' when it isn't one. One word
/// alone (it may be a tempo or a style) isn't enough to go by.
String _name(String s) {
  final t = s
      .replaceAll(_years, ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'^[\s\-–—.,:;|_*]+|[\s\-–—,:;|_*]+$'), '')
      .trim();
  if (_notComposer.hasMatch(t) || _neverTitle.hasMatch(t)) return '';
  if (RegExp(r'\d').hasMatch(t)) return '';
  final words = t
      .split(RegExp(r'[\s.]+'))
      .where((w) => w.replaceAll(_notWords, '').isNotEmpty)
      .toList();
  if (words.length < 2 || words.length > 5) return '';
  const small = {
    'van',
    'von',
    'de',
    'da',
    'di',
    'du',
    'del',
    'der',
    'la',
    'le',
  };
  for (final w in words) {
    if (small.contains(w.toLowerCase())) continue;
    if (w[0] != w[0].toUpperCase() || !_letter.hasMatch(w[0])) return '';
  }
  // A surname, not just initials.
  if (_letter.allMatches(words.last).length < 3) return '';
  return _calmed(t);
}

/// What scanners, cameras and phones call their files, in the languages
/// people have them in; dates are taken out first.
const _emptyWords = {
  'scan', 'scans', 'scanned', 'scanner', 'scanning', 'scansione', 'scannen', //
  'skan', 'skanning', 'numerisation', 'numérisation', 'escaneo', 'digitalizado',
  'camscanner', 'adobe', 'genius', 'tiny', 'img', 'image', 'images', 'imagen',
  'imagem', 'immagine', 'bild', 'photo', 'photos', 'foto', 'pic', 'picture',
  'dsc', 'dscn', 'dscf', 'pxl', 'mvimg', 'cimg', 'whatsapp', 'screenshot',
  'screen', 'shot', 'bildschirmfoto', 'doc', 'docs', 'document', 'documento',
  'dokument', 'file', 'untitled', 'unbenannt', 'unknown', 'noname', 'new',
  'neu', 'page', 'pages', 'seite', 'pdf', 'download', 'output', 'print',
  'copy', 'kopie', 'imslp', 'at', 'am', 'pm', 'edited', 'converted', 'merged',
  'jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov',
  'dec', 'wa', 'hdr', 'kb', 'p', 'v', 'xerox', 'mfp', 'epson', 'brother',
  'canon',
};

final _hex = RegExp(r'^[0-9a-f]{8,}$', caseSensitive: false);

/// Whether a file called [stem] (no extension) says nothing about the
/// music: "scan_0042", "IMG-20260112-WA0003", "Document (3)", "20260112".
bool isEmptyName(String stem) {
  final words = stem
      .toLowerCase()
      .replaceAll(RegExp(r'[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}'), ' ')
      .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true));
  for (final w in words) {
    // Letters and digits run together: "scan0042", "wa0003".
    if (_hex.hasMatch(w) && RegExp(r'\d').hasMatch(w)) continue;
    for (final bit in w.split(RegExp(r'\d+'))) {
      if (bit.isNotEmpty && !_emptyWords.contains(bit)) return false;
    }
  }
  return true;
}
