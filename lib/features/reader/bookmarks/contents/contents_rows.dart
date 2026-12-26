import 'dart:math' as math;
import 'dart:ui';

import '../../../../core/text_reader/text_word.dart';

/// The pieces a book's contents page lists, from its [words]: a title, the
/// page it's on ('' when none could be read) and, when the page has them, a
/// composer. Works with the page numbers after the titles or before them,
/// with dots in between, and in one column or several.
List<List<String>> contentsRows(List<TextWord> words) {
  final lines = [
    for (final line in linesOf(
      _leveled([
        for (final w in words)
          if ((w.sure ?? 100) >= _sureEnough) ..._withoutDots(w),
      ]),
    ))
      _Line(line),
  ];
  if (lines.isEmpty) return const [];
  final numberFirst = _numbersComeFirst(lines);
  final entries = <_Entry>[
    for (final line in lines) ..._entriesOf(line, numberFirst: numberFirst),
  ];
  final rows = _joined(_inReadingOrder(entries));
  // A page number alone at the foot, and the page's own heading.
  rows.removeWhere(
    (e) => e.title.isEmpty || e.page.isEmpty && _heading.hasMatch(e.title),
  );
  // Columns only when they say something for more than a stray line.
  final composers = rows.where((e) => e.composer.isNotEmpty).length;
  final hasComposers = composers > 1 && composers * 3 >= rows.length;
  return [
    for (final e in rows)
      hasComposers
          ? [e.title, e.page, e.composer]
          : [
              [e.title, e.composer].where((s) => s.isNotEmpty).join(' '),
              e.page,
            ],
  ];
}

/// Below this a reader is guessing (when it says how sure it is).
const _sureEnough = 30;

/// [words] with a tilted page's lines level: a title and its page number are
/// too far apart to be found on one line otherwise. The tilt is the one that
/// puts the words on the fewest heights.
List<TextWord> _leveled(List<TextWord> words) {
  if (words.length < 6) return words;
  final bin = middleHeight(words) / 4;
  double worth(double tilt) {
    final heights = <int, int>{};
    for (final w in words) {
      final at = ((w.box.center.dy - tilt * w.box.center.dx) / bin).floor();
      heights[at] = (heights[at] ?? 0) + 1;
    }
    var sum = 0.0;
    for (final MapEntry(key: at, value: n) in heights.entries) {
      sum += n * (n + (heights[at + 1] ?? 0));
    }
    // A steeper tilt may put each title on the line of the next one's page.
    return sum * (1 - 6 * tilt.abs());
  }

  var best = 0.0;
  var most = worth(0) * 1.02;
  for (var i = -24; i <= 24; i++) {
    final tilt = i * 0.002;
    final w = worth(tilt);
    if (w > most) (best, most) = (tilt, w);
  }
  if (best == 0) return words;
  return [
    for (final w in words)
      TextWord(
        w.text,
        w.box.translate(0, -best * w.box.center.dx),
        sure: w.sure,
      ),
  ];
}

final _heading = RegExp(
  r'^(?:table of )?(?:contents|index|inhalt|inhaltsverzeichnis|sommaire'
  r'|table des mati[eè]res|indice|índice|inhoud|title|titles|song|songs|page'
  r'|page no|titel|seite)[\s.:]*(?:page|seite|composer)?[\s.:]*$',
  caseSensitive: false,
);

final _dots = RegExp(r'(?:[.·•…_‥∙]\s?){2,}|…');

/// [w] cut at the dots that lead to a page number ("Leaves......12"); a run
/// of dots alone leaves nothing.
List<TextWord> _withoutDots(TextWord w) {
  if (!_dots.hasMatch(w.text)) {
    return RegExp(r'^[.·•…_\-–—~=,]+$').hasMatch(w.text) ? const [] : [w];
  }
  final out = <TextWord>[];
  final each = w.box.width / w.text.length;
  void add(int from, int to) {
    if (to <= from) return;
    out.add(
      TextWord(
        w.text.substring(from, to),
        Rect.fromLTRB(
          w.box.left + from * each,
          w.box.top,
          w.box.left + to * each,
          w.box.bottom,
        ),
        sure: w.sure,
      ),
    );
  }

  var from = 0;
  for (final m in _dots.allMatches(w.text)) {
    add(from, m.start);
    from = m.end;
  }
  add(from, w.text.length);
  return out;
}

class _Line {
  _Line(this.words) : size = middleHeight(words);

  final List<TextWord> words;
  final double size;

  /// The room before word [i], in line heights.
  double gap(int i) =>
      i == 0 ? 0 : (words[i].box.left - words[i - 1].box.right) / size;
}

/// The page number [text] is, or null. A few letters are taken for the
/// digits they look like, when there's a digit beside them.
String? _pageNumber(String text) {
  final t = text.replaceAll(RegExp(r'''^[\s.(\[pP]+|[\s.,)\]'‘’"]+$'''), '');
  if (t.isEmpty || t.length > 4) return null;
  if (RegExp(r'^\d+$').hasMatch(t)) return '${int.parse(t)}';
  if (!RegExp(r'\d').hasMatch(t)) return null;
  final digits = t
      .replaceAll(RegExp('[lI|]'), '1')
      .replaceAll(RegExp('[oO]'), '0')
      .replaceAll(RegExp('[sS]'), '5')
      .replaceAll('B', '8');
  return RegExp(r'^\d+$').hasMatch(digits) ? '${int.parse(digits)}' : null;
}

/// Whether more lines start with a page number than end with one. A list
/// that is numbered too ("1. Title ... 12") goes by its ends.
bool _numbersComeFirst(List<_Line> lines) {
  var first = 0;
  var last = 0;
  for (final l in lines) {
    if (l.words.length < 2) continue;
    if (_pageNumber(l.words.last.text) != null) last++;
    if (_pageNumber(l.words.first.text) != null) first++;
  }
  return first > last;
}

class _Entry {
  _Entry(this.title, this.page, this.composer, this.box, this.size);

  String title;
  final String page;
  final String composer;
  Rect box;
  final double size;
}

/// The pieces on [line]: more than one where columns share it.
List<_Entry> _entriesOf(_Line line, {required bool numberFirst}) {
  final words = line.words;
  final out = <_Entry>[];
  var from = 0;
  void cut(int to) {
    if (to <= from) return;
    if (_entryOf(line, from, to, numberFirst: numberFirst) case final e?) {
      out.add(e);
    }
    from = to;
  }

  for (var i = 1; i < words.length; i++) {
    // The next column starts after a page number, or with one.
    final next = numberFirst
        ? line.gap(i) > 1.5 && _pageNumber(words[i].text) != null
        : line.gap(i) > 0.8 &&
              _pageNumber(words[i - 1].text) != null &&
              i - 1 > from &&
              _pageNumber(words[i].text) == null &&
              _isPageAt(line, i - 1);
    if (next) cut(i);
  }
  cut(words.length);
  return out;
}

/// Whether the number at [i] stands apart as a page does; in "Sonata 14 in
/// C" it's part of the title.
bool _isPageAt(_Line line, int i) => line.gap(i) > 1 && line.gap(i + 1) > 0.8;

_Entry? _entryOf(_Line line, int from, int to, {required bool numberFirst}) {
  final all = line.words.sublist(from, to);
  final box = all.map((w) => w.box).reduce((a, b) => a.expandToInclude(b));
  var page = '';
  var start = from;
  var end = to;
  if (numberFirst) {
    if (_pageNumber(line.words[from].text) case final p?) {
      page = p;
      start++;
    }
  } else if (to - from > 1) {
    if (_pageNumber(line.words[to - 1].text) case final p?) {
      page = p;
      end--;
    }
  } else if (_pageNumber(all.single.text) case final p?) {
    return _Entry('', p, '', box, line.size);
  }
  // "3. Title": its place in the list.
  if (!numberFirst &&
      end - start > 1 &&
      RegExp(r'^\d{1,3}[.)]$').hasMatch(line.words[start].text)) {
    start++;
  }
  if (start >= end) return null;
  // A wide gap in what's left: the composer has a column of their own.
  var split = end;
  var widest = 1.6;
  for (var i = start + 1; i < end; i++) {
    if (line.gap(i) > widest) (split, widest) = (i, line.gap(i));
  }
  String text(int a, int b) => line.words
      .sublist(a, b)
      .map((w) => w.text)
      .join(' ')
      .replaceAll(RegExp(r'[\s.,_·•]+$'), '');
  return _Entry(
    text(start, split),
    page,
    split < end ? text(split, end) : '',
    box,
    line.size,
  );
}

/// [entries] column by column, each top to bottom.
List<_Entry> _inReadingOrder(List<_Entry> entries) {
  // Columns start where at least a few pieces with a page do, well apart.
  final lefts = [
    for (final e in entries)
      if (e.page.isNotEmpty && e.title.isNotEmpty) e.box.left,
  ]..sort();
  final starts = <double>[];
  var from = 0;
  for (var i = 1; i <= lefts.length; i++) {
    if (i < lefts.length && lefts[i] - lefts[i - 1] < 0.12) continue;
    if (i - from >= math.max(2, lefts.length ~/ 8)) starts.add(lefts[from]);
    from = i;
  }
  int column(_Entry e) {
    var at = 0;
    for (final (i, s) in starts.indexed) {
      if (e.box.left >= s - 0.04) at = i;
    }
    return at;
  }

  final order = [for (final (i, e) in entries.indexed) (i, column(e), e)]
    ..sort((a, b) => a.$2 != b.$2 ? a.$2 - b.$2 : a.$1 - b.$1);
  return [for (final (_, _, e) in order) e];
}

/// [entries] with a title that takes two lines put together: a line without
/// a page, right above one that starts further in.
List<_Entry> _joined(List<_Entry> entries) {
  final out = <_Entry>[];
  for (final e in entries) {
    final above = out.lastOrNull;
    if (above != null &&
        above.page.isEmpty &&
        above.composer.isEmpty &&
        e.page.isNotEmpty &&
        e.title.isNotEmpty &&
        e.box.left - above.box.left > 0.6 * e.size &&
        e.box.top - above.box.bottom < 1.2 * e.size &&
        e.box.top > above.box.top &&
        (above.size / e.size - 1).abs() < 0.25) {
      e
        ..title = '${above.title} ${e.title}'
        ..box = e.box.expandToInclude(above.box);
      out.removeLast();
    }
    out.add(e);
  }
  return out;
}
