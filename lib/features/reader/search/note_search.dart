import 'package:flutter/foundation.dart';

import '../../../core/library/library.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/db/docs_db.dart';
import '../../../core/storage/db/search_db.dart' show hitEnd, hitStart;
import '../../../core/values/value_match.dart';
import '../annotation/ink/ink_json.dart';
import '../annotation/ink/ink_model.dart';
import '../annotation/layers/score_layers.dart';
import '../marks/score_marks.dart';
import '../marks/score_marks_json.dart';

/// What someone writes in a score that search looks through.
enum NoteKind { text, bookmark, practice, button }

/// Something written in score [scoreId]: its [text] and the 0-based [page]
/// it's on (null: a practice note for the whole score).
typedef WrittenNote = ({int scoreId, NoteKind kind, int? page, String text});

/// Everything written in the library's scores, read from storage at once
/// (no score is loaded for it) and kept until something is saved.
class WrittenNotes {
  WrittenNotes._();

  static final shared = WrittenNotes._();

  List<WrittenNote>? _kept;
  (int, int, DocsDb?)? _asOf;

  /// Every note, by score.
  List<WrittenNote> get all {
    if (!AppStorage.persistent) return _inMemory();
    final asOf = (AppStorage.revision, AppStorage.removals, AppStorage.docs);
    // A score window doesn't hear of the main app's saves.
    if (_kept case final kept? when asOf == _asOf && !AppStorage.readOnly) {
      return kept;
    }
    _asOf = asOf;
    return _kept = _read();
  }

  /// The notes holding every word of [query] (case and accents ignored) in
  /// the current library's scores: by score, the most recently opened
  /// first, then by page.
  List<WrittenNote> find(String query) {
    final words = _words(query);
    if (words.isEmpty) return const [];
    final order = {
      for (final (i, s) in Library.shared.visibleScores.indexed) s.id: i,
    };
    // A piece keeps marks for pages of its book it no longer shows.
    final pages = {
      for (final s in Library.shared.visibleScores)
        if (s.isItem) s.id: s.pages,
    };
    bool shows(WrittenNote n) => switch (pages[n.scoreId]) {
      final count? => (n.page ?? 0) < count,
      null => true,
    };
    final found = [
      for (final n in all)
        if (order.containsKey(n.scoreId) && shows(n))
          if (foldValue(n.text) case final t when words.every(t.contains)) n,
    ];
    return found..sort((a, b) {
      final byScore = order[a.scoreId]!.compareTo(order[b.scoreId]!);
      return byScore != 0 ? byScore : (a.page ?? -1).compareTo(b.page ?? -1);
    });
  }

  static List<WrittenNote> _read() {
    final docs = AppStorage.docs;
    // What's waiting to be saved is newer than the database's rows.
    final unsaved = AppStorage.unsaved;
    final out = <WrittenNote>[];
    final own = <int, Set<int>>{};
    // Text on a deleted layer is kept for its undo only.
    bool onLayer(int score, int layer) =>
        SharedLayers.byId(layer) != null ||
        (own[score] ??= {
          for (final l in AnnotationLayer.listFromJson(
            AppStorage.readInkLayers(score),
          ))
            l.id,
        }).contains(layer);
    try {
      for (final t in docs?.typedTexts() ?? const <TypedText>[]) {
        if (unsaved.contains('ink/${t.scoreId}')) continue;
        if (!onLayer(t.scoreId, t.layer)) continue;
        _add(out, t.scoreId, NoteKind.text, t.page, t.text);
      }
      for (final MapEntry(key: id, value: json)
          in (docs?.writtenMarks() ?? const {}).entries) {
        if (!unsaved.contains('marks/$id')) {
          _addMarks(out, marksFromJson(id, json));
        }
      }
    } on Object catch (e) {
      debugPrint('Could not read the notes: $e');
    }
    for (final name in unsaved) {
      final slash = name.indexOf('/');
      final id = slash < 0 ? null : int.tryParse(name.substring(slash + 1));
      if (id == null) continue;
      if (name.startsWith('ink/')) {
        final pages = <int, List<InkItem>>{};
        inkFromJson(pages, AppStorage.read(name) ?? const {});
        _addInk(out, id, pages, (l) => onLayer(id, l));
      } else if (name.startsWith('marks/')) {
        if (AppStorage.read(name) case final json?) {
          _addMarks(out, marksFromJson(id, json));
        }
      }
    }
    return out;
  }

  /// Nothing is saved (the sample library): the scores as they are now.
  static List<WrittenNote> _inMemory() {
    final out = <WrittenNote>[];
    for (final s in Library.shared.visibleScores) {
      final ink = ScoreInk.of(s.id);
      _addInk(out, s.id, ink.pages, (l) => ink.layerById(l) != null);
      _addMarks(out, ScoreMarks.of(s.id));
    }
    return out;
  }

  static void _addInk(
    List<WrittenNote> out,
    int id,
    Map<int, List<InkItem>> pages,
    bool Function(int layer) onLayer,
  ) {
    for (final MapEntry(key: page, value: items) in pages.entries) {
      for (final i in items) {
        if (i.kind != InkKind.text || !onLayer(i.layer)) continue;
        _add(out, id, NoteKind.text, page, i.text);
      }
    }
  }

  static void _addMarks(List<WrittenNote> out, ScoreMarks m) {
    for (final b in m.bookmarks) {
      // One that's an item of its own is among the scores already.
      if (!b.ownItem) _add(out, m.id, NoteKind.bookmark, b.start, b.title);
    }
    for (final n in m.notes) {
      _add(out, m.id, NoteKind.practice, n.page, n.text);
    }
    for (final b in m.buttons) {
      if (b.action != ButtonAction.note) continue;
      final text = [
        for (final t in [b.label, b.value])
          if (t.trim().isNotEmpty) t.trim(),
      ].join(': ');
      _add(out, m.id, NoteKind.button, b.page, text);
    }
  }

  static void _add(
    List<WrittenNote> out,
    int id,
    NoteKind kind,
    int? page,
    String text,
  ) {
    if (text.trim().isEmpty) return;
    out.add((scoreId: id, kind: kind, page: page, text: text));
  }
}

final _spaces = RegExp(r'\s+');

List<String> _words(String query) => [
  for (final w in foldValue(query).split(_spaces))
    if (w.isNotEmpty) w,
];

bool _isAccent(int c) => c >= 0x0300 && c <= 0x036F;

/// [text] on one line, starting a few words before the first place it holds
/// [query] (else [query]'s first word), with that place between [hitStart]
/// and [hitEnd].
String markMatch(String text, String query) {
  final line = text.trim().replaceAll(_spaces, ' ');
  // The text folded a character at a time, and where in [line] each folded
  // letter comes from (folding can make text longer or shorter).
  final folded = StringBuffer();
  final from = <int>[];
  var at = 0;
  for (final r in line.runes) {
    final c = String.fromCharCode(r);
    final f = _isAccent(r) ? '' : (c == ' ' ? ' ' : foldValue(c));
    folded.write(f);
    from.addAll(List.filled(f.length, at));
    at += c.length;
  }
  from.add(line.length);
  final words = _words(query);
  if (words.isEmpty) return line;
  var match = words.join(' ');
  var start = folded.toString().indexOf(match);
  if (start < 0) {
    match = words.first;
    start = folded.toString().indexOf(match);
  }
  if (start < 0) return line;
  final a = from[start];
  // To the end of the letter the match ends in, all of it ("ß" folds to
  // two), with any accent after it.
  final last = from[start + match.length - 1];
  var b = from.firstWhere((i) => i > last, orElse: () => line.length);
  while (b < line.length && _isAccent(line.codeUnitAt(b))) {
    b++;
  }
  const lead = 24;
  var cut = 0;
  if (a > lead) {
    final space = line.indexOf(' ', a - lead);
    cut = space >= 0 && space < a ? space + 1 : a;
  }
  return '${cut > 0 ? '…' : ''}${line.substring(cut, a)}'
      '$hitStart${line.substring(a, b)}$hitEnd${line.substring(b)}';
}
