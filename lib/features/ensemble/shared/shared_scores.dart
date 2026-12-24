import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/library/library.dart';
import '../../../core/models/item_uid.dart';
import '../../../core/models/score.dart';
import '../../../core/storage/app_storage.dart';
import '../../reader/annotation/ink/ink_json.dart';
import '../../reader/annotation/ink/ink_model.dart';
import '../../reader/annotation/stamps/carried_images.dart';
import '../../reader/marks/score_marks.dart';
import '../../reader/marks/score_marks_json.dart';
import 'own_markings.dart';
import 'pdf_key.dart';
import 'shared_session.dart';

export 'shared_session.dart';

part 'shared_scores_keep.dart';

/// The scores a leader shared with this device while playing together. They
/// open in the reader like any other but aren't in the library, so they're
/// not in its lists, search, recents, backups or sync. Each has a negative
/// id, which nothing in the library has, and its files are beside the
/// library's folder ([AppStorage.sharedFolder]):
///
/// - `files/<hash>.pdf` the PDFs, and `.part` those still coming;
/// - `docs/ink/<id>.json`, `docs/marks/<id>.json` the markings now;
/// - `base/<id>.json` the markings as the leader sent them;
/// - `own/<key>.json` a player's own markings on a PDF that was shared
///   before, for when it is again, of each score with that PDF by itself;
/// - `shared.json` the sessions and their scores ([SharedSession]).
///
/// When a session ends, what the leader chose decides ([SharedSession.keep]):
/// the player is asked whether to keep the scores, or they're removed and
/// the player is told. A score being read goes once the reader leaves it.
class SharedScores extends ChangeNotifier {
  SharedScores({this.name = 'shared', int firstId = -1}) : _next = firstId;

  static final shared = SharedScores();

  /// The index file's name (tests run two devices in one folder).
  final String name;

  /// The id the next score gets.
  int _next;

  final List<SharedSession> sessions = [];

  /// How many readers show each score now.
  final _open = <int, int>{};

  /// Told when a score is gone (its tabs close).
  void Function(int id)? onGone;

  /// Off where nothing is saved (widget tests).
  static bool get available => AppStorage.persistent && !AppStorage.readOnly;

  /// Whether [s] is one of these rather than one of the library's.
  static bool has(Score s) => s.id < 0;

  static File _file(String relative) =>
      AppStorage.file('${AppStorage.sharedFolder}/$relative');

  File get _index => _file('$name.json');

  static File pdfFile(String hash) => _file('files/$hash.pdf');
  static File partFile(String hash) => _file('files/$hash.part');

  /// Reads what the last run left. Its sessions are over: the app was
  /// closed before they ended, so that is finished now.
  Future<void> load() async {
    if (!available) return;
    sessions.clear();
    _open.clear();
    try {
      if (_index.existsSync()) {
        final j = jsonDecode(_index.readAsStringSync()) as Map;
        _next = (j['next'] as num?)?.toInt() ?? _next;
        sessions.addAll([
          for (final s in (j['sessions'] as List?) ?? const [])
            if (s is Map) SharedSession.fromJson(s.cast()),
        ]);
      }
    } on Object catch (e) {
      debugPrint('Could not read the shared scores: $e');
    }
    for (final s in [...sessions]) {
      // Waiting for a reader that went with the app.
      for (final e in [...s.entries]) {
        if (e.leaving) _drop(s, e);
      }
      end(s.id);
      if (s.answered) _tidy(s);
    }
    _sweep();
    notifyListeners();
  }

  void _save() {
    if (!available) return;
    final f = _index;
    f.parent.createSync(recursive: true);
    final tmp = File('${f.path}.tmp')
      ..writeAsStringSync(
        jsonEncode({
          'next': _next,
          'sessions': [for (final s in sessions) s.toJson()],
        }),
        flush: true,
      );
    tmp.renameSync(f.path);
  }

  SharedSession? session(String id) =>
      sessions.where((s) => s.id == id).firstOrNull;

  SharedEntry? _entry(int id) {
    for (final s in sessions) {
      for (final e in s.entries) {
        if (e.id == id) return e;
      }
    }
    return null;
  }

  /// The shared score with [id], while it's here.
  Score? scoreById(int id) => _entry(id)?.score;

  /// The library's id for shared score [id], once the player kept it.
  int? keptAs(int id) => _entry(id)?.keptAs;

  /// Who shared score [id].
  String? leaderOf(int id) => sessions
      .where((s) => s.entries.any((e) => e.id == id))
      .firstOrNull
      ?.leader;

  /// The session [id] led by [leader] is going on (again): what it shared
  /// so far is used, with nothing to decide yet.
  SharedSession begin(String id, {required String leader, required bool keep}) {
    var s = session(id);
    if (s == null) {
      s = SharedSession(id: id, leader: leader, keep: keep);
      sessions.add(s);
    }
    s
      ..leader = leader
      ..keep = keep
      ..over = false
      ..left = false
      ..answered = false;
    for (final e in s.entries) {
      if (e.keptAs == null && !s.replaced(e)) e.leaving = false;
    }
    if (s.entries.isNotEmpty) _save();
    notifyListeners();
    return s;
  }

  /// Takes in a score of session [s] whose PDF has arrived: [meta] as the
  /// leader's library has it, with the leader's [ink] (if it's sent) and
  /// [marks], and this player's own markings from an earlier session.
  SharedEntry add(
    SharedSession s, {
    required String uid,
    required String key,
    required String hash,
    required String extraHash,
    required Map<String, Object?> meta,
    required Map<String, Object?> ink,
    required Map<String, Object?> marks,
  }) {
    // The replacement may reuse the PDF when only the markings changed.
    for (final old in [...s.entries]) {
      if (old.uid == uid) {
        old.leaving = true;
        if (!_open.containsKey(old.id)) _drop(s, old, replacingHash: hash);
      }
    }
    final id = _next--;
    final theirs = inkFromLeader(unpackStampImages(ink));
    final base = (
      ink: _normalInk(theirs.ink),
      marks: _normalMarks(marksFromLeader(marks)),
    );
    // A copy still open, or waiting for the player's answer, has markings
    // of theirs not set aside yet. Not another score of this session with
    // the same PDF: that one goes on with its own.
    for (final old in [
      for (final o in sessions)
        for (final e in o.entries)
          if (e.key == key &&
              (o != s || e.uid == uid) &&
              e.keptAs == null &&
              !e.passedOn)
            e,
    ]) {
      _stashOwn(old);
      old.passedOn = true;
    }
    final own = _ownOf(key, uid);
    _writeJson(_file('base/$id.json'), {'ink': base.ink, 'marks': base.marks});
    AppStorage.write(
      'ink/$id',
      withOwnInk(base.ink, (own?['ink'] as Map?)?.cast() ?? const {}),
    );
    AppStorage.write(
      'marks/$id',
      withOwnMarks(base.marks, (own?['marks'] as Map?)?.cast() ?? const {}),
    );
    final entry = SharedEntry(
      key: key,
      hash: hash,
      extraHash: extraHash,
      leaderLayers: theirs.leaderLayers,
      myLayer: theirs.myLayer,
      score: Score.fromJson({
        ...meta,
        'id': id,
        'uid': uid,
        'file': '${AppStorage.sharedFolder}/files/$hash.pdf',
      }),
    );
    s.entries.add(entry);
    _save();
    notifyListeners();
    return entry;
  }

  /// A reader shows score [id], or ([shown] false) has left it: one that
  /// was waiting for that goes now.
  void reading(int id, {required bool shown}) {
    if (id >= 0) return;
    if (shown) {
      _open[id] = (_open[id] ?? 0) + 1;
      return;
    }
    final n = (_open[id] ?? 1) - 1;
    if (n > 0) {
      _open[id] = n;
      return;
    }
    _open.remove(id);
    for (final s in sessions) {
      final e = s.entries.where((e) => e.id == id && e.leaving).firstOrNull;
      if (e == null) continue;
      _drop(s, e);
      _tidy(s);
      break;
    }
  }

  /// Session [id] is over: the leader ended it, or the player [left]. What
  /// may not be kept goes; the rest waits for the player's answer.
  void end(String id, {bool left = false}) {
    final s = session(id);
    if (s == null || s.over) return;
    s
      ..over = true
      ..left = left;
    if (s.entries.isEmpty) {
      sessions.remove(s);
    } else if (!s.keep) {
      s.ownKept = s.entries.any(_hasOwn);
      s.removed = s.entries.length;
      _removeAll(s);
    }
    _save();
    notifyListeners();
  }

  /// The first ended session the player hasn't answered yet: whether to
  /// keep its scores, or that they were removed.
  SharedSession? get pending =>
      sessions.where((s) => s.over && !s.answered).firstOrNull;

  /// The player read that session [s]'s scores were removed.
  void acknowledge(SharedSession s) {
    s.answered = true;
    _tidy(s);
  }

  /// Remove: as if keeping weren't allowed.
  void removeAll(SharedSession s) {
    s.answered = true;
    _removeAll(s);
    _tidy(s);
  }

  void _removeAll(SharedSession s) {
    for (final e in [...s.entries]) {
      e.leaving = true;
      if (!_open.containsKey(e.id)) _drop(s, e);
    }
  }

  /// Forgets a session with nothing left to say or remove.
  void _tidy(SharedSession s) {
    if (s.over && s.answered && s.entries.isEmpty) sessions.remove(s);
    _save();
    notifyListeners();
  }

  /// Removes [e], keeping the player's own markings on it (unless they went
  /// into the library with it).
  void _drop(SharedSession s, SharedEntry e, {String? replacingHash}) {
    if (e.keptAs == null && !e.passedOn) _stashOwn(e);
    s.entries.remove(e);
    for (final doc in ['ink', 'marks', 'practice', 'pages']) {
      AppStorage.remove('$doc/${e.id}');
    }
    ScoreInk.forget(e.id);
    ScoreMarks.forget(e.id);
    _delete(_file('base/${e.id}.json'));
    final used =
        replacingHash == e.hash ||
        sessions.any((s) => s.entries.any((o) => o.hash == e.hash));
    if (!used) _delete(pdfFile(e.hash));
    onGone?.call(e.id);
  }

  ({Map<String, Object?> ink, Map<String, Object?> marks}) _own(SharedEntry e) {
    final base = _readJson(_file('base/${e.id}.json'));
    return (
      ink: ownInk(
        _plain(ScoreInk.of(e.id).toJson()),
        ((base?['ink'] as Map?) ?? const {}).cast(),
        leaderLayers: e.leaderLayers,
        myLayer: e.myLayer,
      ),
      marks: ownMarks(
        _plain(marksToJson(ScoreMarks.of(e.id))),
        ((base?['marks'] as Map?) ?? const {}).cast(),
      ),
    );
  }

  bool _hasOwn(SharedEntry e) {
    final own = _own(e);
    return hasOwnMarkings(own.ink, own.marks);
  }

  /// Keeps the player's own markings on [e] by themselves: not the PDF, and
  /// nothing of the leader's. `scores` in the file has them by the score's
  /// uid, the latest last (empty: none); beside it are the latest ones, for
  /// another score with that PDF.
  void _stashOwn(SharedEntry e) {
    final own = _own(e);
    final f = _ownFile(e.key);
    final had = (_readJson(f)?['scores'] as Map?)?.cast<String, Object?>();
    final scores = {...?had}..remove(e.uid);
    scores[e.uid] = {
      if (hasOwnMarkings(own.ink, own.marks)) ...{
        'title': e.score.title,
        'ink': own.ink,
        'marks': own.marks,
      },
    };
    final last = scores.values
        .cast<Map<Object?, Object?>>()
        .where((m) => m.isNotEmpty)
        .lastOrNull;
    if (last == null) return _delete(f);
    _writeJson(f, {...last.cast<String, Object?>(), 'scores': scores});
  }

  /// The player's own markings set aside for score [uid] with PDF [key]:
  /// its own, else the latest on another with that PDF.
  static Map<String, Object?>? _ownOf(String key, String uid) {
    final all = _readJson(_ownFile(key));
    return ((all?['scores'] as Map?)?[uid] as Map?)?.cast() ?? all;
  }

  static File _ownFile(String key) =>
      _file('own/${key.replaceAll(RegExp('[^A-Za-z0-9-]'), '_')}.json');

  /// Deletes files no session has (a PDF that was open when it should have
  /// gone, a download that stopped).
  void _sweep() {
    final ids = {
      for (final s in sessions)
        for (final e in s.entries) e.id,
    };
    final hashes = {
      for (final s in sessions)
        for (final e in s.entries) e.hash,
    };
    void clean(String folder, bool Function(String name) keep) {
      final dir = Directory(_file(folder).path);
      if (!dir.existsSync()) return;
      for (final f in dir.listSync().whereType<File>()) {
        final name = f.uri.pathSegments.last;
        if (!keep(name.substring(0, name.indexOf('.')))) _delete(f);
      }
    }

    clean('files', hashes.contains);
    for (final folder in ['base', 'docs/ink', 'docs/marks', 'docs/practice']) {
      clean(folder, (n) => ids.contains(int.tryParse(n)));
    }
  }

  static void _delete(File f) {
    try {
      if (f.existsSync()) f.deleteSync();
    } on FileSystemException {
      // Still open somewhere: the next start's sweep takes it.
    }
  }

  static Map<String, Object?>? _readJson(File f) {
    try {
      if (!f.existsSync()) return null;
      return (jsonDecode(f.readAsStringSync()) as Map).cast();
    } on Object {
      return null;
    }
  }

  static void _writeJson(File f, Map<String, Object?> j) {
    f.parent.createSync(recursive: true);
    f.writeAsStringSync(jsonEncode(j), flush: true);
  }
}

/// [j] as it reads back from a file, so it compares with one that was.
Map<String, Object?> _plain(Map<String, Object?> j) =>
    (jsonDecode(jsonEncode(j)) as Map).cast();

/// Ink and marks as this version of the app writes them: another one may
/// put the same thing a little differently.
Map<String, Object?> _normalInk(Map<String, Object?> ink) {
  final pages = <int, List<InkItem>>{};
  inkFromJson(pages, ink);
  return _plain({'layers': ?ink['layers'], ...inkToJson(pages)});
}

Map<String, Object?> _normalMarks(Map<String, Object?> marks) =>
    _plain(marksToJson(marksFromJson(0, marks)));
