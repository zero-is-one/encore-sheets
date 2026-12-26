import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../error_log.dart';
import '../models/score.dart';
import '../storage/app_storage.dart';
import 'file_hash.dart';
import 'library.dart';
import 'pdf_sources.dart';

/// A score as it was before its PDF was rewritten (a page edit here, or
/// one that arrived by sync): its [pages] then, and when it was replaced.
/// [uid], [title] and [composer] are the score's, and [source] is where
/// that PDF came from (null: not known).
class EarlierVersion {
  const EarlierVersion({
    required this.id,
    required this.uid,
    required this.title,
    required this.composer,
    required this.pages,
    required this.changedAt,
    required this.bytes,
    this.source,
    this._redated,
  });

  factory EarlierVersion._fromJson(Map<String, Object?> j) => EarlierVersion(
    id: j['id']! as int,
    uid: j['uid']! as String,
    title: j['title'] as String? ?? '',
    composer: j['composer'] as String? ?? '',
    pages: j['pages'] as int? ?? 1,
    changedAt: DateTime.parse(j['changedAt']! as String),
    bytes: j['bytes'] as int? ?? 0,
    source: switch (j['source']) {
      final Map<Object?, Object?> s => PdfSource.fromJson(s.cast()),
      _ => null,
    },
    redated: DateTime.tryParse(j['keptSince'] as String? ?? ''),
  );

  final int id;
  final String uid;
  final String title;
  final String composer;
  final int pages;
  final DateTime changedAt;

  /// The room its files take.
  final int bytes;
  final PdfSource? source;

  /// When its days here began, when [changedAt] can't be right: the clock
  /// was behind then.
  final DateTime? _redated;

  /// When its [Library.keepDays] here began.
  DateTime get keptSince => _redated ?? changedAt;

  /// [pending]: see [EarlierVersions.keep].
  Map<String, Object?> _toJson({required bool pending}) => {
    'id': id,
    'uid': uid,
    'title': title,
    'composer': composer,
    'pages': pages,
    'changedAt': changedAt.toIso8601String(),
    'bytes': bytes,
    'source': ?source?.toJson(),
    'keptSince': ?_redated?.toIso8601String(),
    if (pending) 'pending': true,
  };

  EarlierVersion _with({String? uid, DateTime? keptSince}) => EarlierVersion(
    id: id,
    uid: uid ?? this.uid,
    title: title,
    composer: composer,
    pages: pages,
    changedAt: changedAt,
    bytes: bytes,
    source: source,
    redated: keptSince ?? _redated,
  );
}

/// What an [EarlierVersion] holds: the PDF, and the score's ink and marks
/// as their documents have them.
typedef EarlierContent = ({
  Uint8List pdf,
  Map<String, Object?> ink,
  Map<String, Object?> marks,
});

/// The earlier versions of scores, shown in the Trash and erased like it
/// [Library.keepDays] after they were replaced.
///
/// Kept in `earlier-versions`, beside the library folder rather than in
/// it, so they stay on this device: sync, backups and restores don't see
/// them. Each is three files: `<id>.pdf`, `<id>.marks.json` (ink and
/// marks) and, written last, `<id>.json` (the rest). In memory only when
/// storage isn't initialised, as in tests.
class EarlierVersions extends ChangeNotifier {
  EarlierVersions._();

  static final shared = EarlierVersions._();

  /// The newest versions kept of each score.
  static const maxPerScore = 5;

  /// The room all versions may take together. Over it the oldest go, but
  /// never a score's newest.
  static const maxBytes = 1024 * 1024 * 1024;

  final List<EarlierVersion> _all = [];
  final Map<int, EarlierContent> _memory = {};
  Timer? _settling;

  /// The ids of those kept for a PDF that isn't written yet: they push out no
  /// others, as nothing may come of it, and aren't pushed out. Saved with
  /// them: the app may be ended before it is ([settleLeft]).
  final Set<int> _pending = {};

  /// Newest first.
  List<EarlierVersion> get all => List.unmodifiable(_all);

  static Directory? get _dir {
    final root = AppStorage.root;
    return root == null
        ? null
        : Directory(
            '${root.parent.path}${Platform.pathSeparator}earlier-versions',
          );
  }

  static File _file(int id, String ending) =>
      File('${_dir!.path}${Platform.pathSeparator}$id$ending');

  /// Reads what's kept. What's due goes once the library is open
  /// ([purgeExpired], [settleLeft]).
  Future<void> load() async {
    _settling?.cancel();
    _all.clear();
    _memory.clear();
    _pending.clear();
    final dir = _dir;
    if (dir == null || AppStorage.readOnly || !dir.existsSync()) {
      return notifyListeners();
    }
    try {
      final files = [
        await for (final e in dir.list())
          if (e is File) e,
      ];
      for (final f in files) {
        final name = f.uri.pathSegments.last;
        if (!RegExp(r'^\d+\.json$').hasMatch(name)) continue;
        try {
          final json = jsonDecode(await f.readAsString()) as Map;
          final v = EarlierVersion._fromJson(json.cast());
          _all.add(v);
          if (json['pending'] == true) _pending.add(v.id);
        } on Object catch (e, stack) {
          ErrorLog.record('reading an earlier version', e, stack);
        }
      }
      _all.sort((a, b) => b.id.compareTo(a.id));
      // What was left when the app closed while keeping one. (Not a new
      // one: it may be on its way now.)
      final old = DateTime.now().subtract(const Duration(days: 1));
      for (final f in files) {
        final id = int.tryParse(f.uri.pathSegments.last.split('.').first);
        if (id == null || id > old.microsecondsSinceEpoch) continue;
        if (!_file(id, '.json').existsSync()) _delete(f);
      }
    } on Object catch (e, stack) {
      ErrorLog.record('reading the earlier versions', e, stack);
    }
    trim();
    notifyListeners();
  }

  /// Keeps [s] as it is now: its PDF (copied from [file], or [pdf]) with
  /// its [ink] and [marks]. When it's [pending], the PDF that replaces it is
  /// still to be written: it counts for the limits once [written] says so.
  Future<EarlierVersion> keep(
    Score s, {
    required Map<String, Object?> ink,
    required Map<String, Object?> marks,
    File? file,
    Uint8List? pdf,
    bool pending = false,
  }) async {
    final now = DateTime.now();
    var id = now.microsecondsSinceEpoch;
    if (_all.firstOrNull case final v? when v.id >= id) id = v.id + 1;
    EarlierVersion version(int bytes) => EarlierVersion(
      id: id,
      uid: s.uid,
      title: s.title,
      composer: s.composer,
      pages: s.pages,
      changedAt: now,
      bytes: bytes,
      source: PdfSources.shared.of(s.uid),
    );

    final EarlierVersion kept;
    if (_dir case final dir?) {
      final to = _file(id, '.pdf');
      final rest = _file(id, '.marks.json');
      final info = _file(id, '.json');
      try {
        await dir.create(recursive: true);
        if (file != null) {
          await file.copy(to.path);
        } else {
          await to.writeAsBytes(pdf!, flush: true);
        }
        await rest.writeAsString(
          jsonEncode({'ink': ink, 'marks': marks}),
          flush: true,
        );
        kept = version(await to.length() + await rest.length());
        await info.writeAsString(
          jsonEncode(kept._toJson(pending: pending)),
          flush: true,
        );
      } on Object {
        [info, rest, to].forEach(_delete);
        rethrow;
      }
    } else {
      final bytes = pdf ?? await file!.readAsBytes();
      kept = version(bytes.length);
      _memory[id] = (pdf: bytes, ink: ink, marks: marks);
    }
    _all.insert(0, kept);
    pending ? _pending.add(id) : trim();
    notifyListeners();
    return kept;
  }

  /// The PDF that pending [v] made way for is there. The limits are applied
  /// after [settle], so an edit that's undone meanwhile hasn't pushed out an
  /// older version.
  void written(EarlierVersion v, {Duration settle = Duration.zero}) {
    if (_pending.remove(v.id)) {
      final i = _all.indexWhere((x) => x.id == v.id);
      if (i >= 0) _replace(i, _all[i]);
    }
    if (settle == Duration.zero) return trim();
    _settling?.cancel();
    _settling = Timer(settle, trim);
  }

  /// Settles those still pending from when the app was last ended
  /// ([settlePending]), now that the library is open.
  Future<void> settleLeft() async {
    for (final v in [..._all]) {
      if (_pending.contains(v.id)) await settlePending(v);
    }
  }

  /// For pending [v], when it isn't known whether the PDF it made way for was
  /// written: it was if the score has another PDF now ([written]). If it's
  /// still the same one, [v] is a copy of what's there, and goes. When that
  /// can't be told, [v] stays pending.
  Future<void> settlePending(EarlierVersion v) async {
    final bool same;
    try {
      final score = Library.shared.scoreByUid(v.uid);
      final path = score == null ? null : Library.pathOf(score);
      if (path == null) return;
      final now = File(path);
      final kept = _file(v.id, '.pdf');
      same =
          await now.length() == await kept.length() &&
          await hashFile(now) == await hashFile(kept);
    } on Object catch (e, stack) {
      ErrorLog.record('looking at an earlier version', e, stack);
      return;
    }
    same ? remove(v) : written(v);
  }

  /// What [v] holds. Throws when its files are gone.
  Future<EarlierContent> read(EarlierVersion v) async {
    if (_memory[v.id] case final c?) return c;
    if (_dir == null) throw StateError('No earlier version ${v.id}');
    final rest =
        jsonDecode(await _file(v.id, '.marks.json').readAsString()) as Map;
    return (
      pdf: await _file(v.id, '.pdf').readAsBytes(),
      ink: (rest['ink'] as Map).cast<String, Object?>(),
      marks: (rest['marks'] as Map).cast<String, Object?>(),
    );
  }

  /// Erases [v] for good.
  void remove(EarlierVersion v) => _erase([v]);

  /// Erases every version of the score [uid] (erased itself).
  void removeFor(String uid) => _erase([
    for (final v in _all)
      if (v.uid == uid) v,
  ]);

  void clear() => _erase([..._all]);

  /// Erases the versions replaced more than [Library.keepDays] ago. Those
  /// said to be from before their score was added were kept while the clock
  /// was behind: they get their days from now.
  void purgeExpired() {
    final now = DateTime.now();
    final cutoff = now.subtract(const Duration(days: Library.keepDays));
    final old = <EarlierVersion>[];
    for (final (i, v) in _all.indexed.toList()) {
      if (!v.keptSince.isBefore(cutoff)) continue;
      final added = Library.shared.scoreByUid(v.uid)?.addedAt;
      if (datedTooEarly(v.keptSince, [added], now)) {
        _replace(i, v._with(keptSince: now));
      } else {
        old.add(v);
      }
    }
    _erase(old);
  }

  /// Puts [v] in the place of the version at [index], and saves it. When it
  /// can't be saved, what was saved of it stays.
  void _replace(int index, EarlierVersion v) {
    _all[index] = v;
    if (_dir == null) return;
    final part = _file(v.id, '.json.tmp');
    try {
      part
        ..writeAsStringSync(
          jsonEncode(v._toJson(pending: _pending.contains(v.id))),
          flush: true,
        )
        ..renameSync(_file(v.id, '.json').path);
    } on FileSystemException catch (e, stack) {
      ErrorLog.record('saving an earlier version', e, stack);
      _delete(part);
    }
  }

  /// Score [from] is now known as [to] (see
  /// [LibrarySync.renameScoreUid]).
  void renameUid(String from, String to) {
    for (final (i, v) in _all.indexed) {
      if (v.uid == from) _replace(i, v._with(uid: to));
    }
  }

  /// Erases what's beyond [maxPerScore] and [bytes], the pending aside.
  void trim({int bytes = maxBytes}) {
    _settling?.cancel();
    final seen = <String, int>{};
    final over = <EarlierVersion>[];
    final spare = <EarlierVersion>[];
    var size = 0;
    for (final v in _all) {
      if (_pending.contains(v.id)) continue;
      final n = seen[v.uid] = (seen[v.uid] ?? 0) + 1;
      if (n > maxPerScore) {
        over.add(v);
        continue;
      }
      size += v.bytes;
      if (n > 1) spare.add(v);
    }
    for (final v in spare.reversed) {
      if (size <= bytes) break;
      over.add(v);
      size -= v.bytes;
    }
    _erase(over);
  }

  void _erase(List<EarlierVersion> gone) {
    if (gone.isEmpty) return;
    final ids = {for (final v in gone) v.id};
    _all.removeWhere((v) => ids.contains(v.id));
    for (final id in ids) {
      _memory.remove(id);
      _pending.remove(id);
      if (_dir == null) continue;
      for (final ending in ['.json', '.marks.json', '.pdf']) {
        _delete(_file(id, ending));
      }
    }
    notifyListeners();
  }

  /// Deletes [f]; one that can't be just now is left for a later launch.
  static void _delete(File f) {
    try {
      if (f.existsSync()) f.deleteSync();
    } on FileSystemException catch (e) {
      debugPrint('Could not delete ${f.path}: $e');
    }
  }
}
