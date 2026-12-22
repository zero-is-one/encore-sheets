import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/models/item_uid.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/replace_file.dart';
import '../templates.dart';
import 'paper.dart';

/// The PDFs the user keeps as blank paper, and the paper used last. Saved
/// to `papers.json`, with the PDFs under `papers/`, so backups carry them;
/// sync does too.
class OwnPapers extends ChangeNotifier {
  OwnPapers._() {
    _read();
    unawaited(_clearRemoved([...gone.entries]));
  }

  static final shared = OwnPapers._();

  static const doc = 'papers';

  /// How long a removed paper's PDF stays, for Undo and for snapshots that
  /// still list it.
  static const _keepRemoved = Duration(days: 30);

  final List<OwnPaper> items = [];

  /// Removed papers by uid, and when (UTC), so sync removes them elsewhere.
  final Map<String, DateTime> gone = {};

  String _last = '';

  /// PDFs kept in memory when there's no library folder (tests).
  final _memory = <String, Uint8List>{};

  OwnPaper? byUid(String uid) => items.where((p) => p.uid == uid).firstOrNull;

  /// The paper used last: staff paper at first, or once it's gone.
  Paper get lastUsed =>
      byUid(_last) ??
      BuiltInPaper(
        ScoreTemplate.values.asNameMap()[_last] ?? ScoreTemplate.staff,
      );

  set lastUsed(Paper p) {
    if (_last == p.key) return;
    _last = p.key;
    _save();
  }

  /// Keeps the PDF [bytes] of [pages] pages as a paper called [name].
  Future<OwnPaper> add(
    String name,
    Uint8List bytes, {
    required int pages,
  }) async {
    final now = DateTime.now().toUtc();
    final p = OwnPaper(
      uid: newUid(),
      name: name,
      addedAt: now,
      updatedAt: now,
      pages: pages,
    );
    if (AppStorage.persistent) {
      // Nothing stays behind when it doesn't fit.
      await replaceFile(AppStorage.file(p.file), bytes);
    } else {
      _memory[p.uid] = bytes;
    }
    items.add(p);
    _changed();
    return p;
  }

  /// [p]'s PDF. Throws a [FileSystemException] when it isn't here (still
  /// downloading after a restore, say).
  Future<Uint8List> read(OwnPaper p) async {
    if (AppStorage.persistent) return AppStorage.file(p.file).readAsBytes();
    return _memory[p.uid] ??
        (throw FileSystemException('No such paper', p.file));
  }

  void rename(String uid, String name) {
    final i = items.indexWhere((p) => p.uid == uid);
    if (i < 0 || items[i].name == name) return;
    items[i] = items[i].copyWith(name: name, updatedAt: DateTime.now().toUtc());
    _changed();
  }

  /// Removes paper [uid]. Its PDF stays for a while (see [restore]).
  void remove(String uid) => putGone(uid, DateTime.now().toUtc());

  /// Puts back [p], removed from [index] (undo).
  void restore(OwnPaper p, int index) {
    if (byUid(p.uid) != null) return;
    gone.remove(p.uid);
    // Dated now, so it wins over the removal if that has synced already.
    items.insert(
      index.clamp(0, items.length),
      p.copyWith(updatedAt: DateTime.now().toUtc()),
    );
    _changed();
  }

  /// Adds or replaces [p] as another device has it (sync), its PDF already
  /// in place.
  void put(OwnPaper p) {
    gone.remove(p.uid);
    final i = items.indexWhere((x) => x.uid == p.uid);
    i < 0 ? items.add(p) : items[i] = p;
    _changed();
  }

  /// Removes paper [uid], removed [at].
  void putGone(String uid, DateTime at) {
    items.removeWhere((p) => p.uid == uid);
    gone[uid] = at.toUtc();
    _changed();
  }

  /// Reads `papers.json` again (after a restore).
  void reload() {
    _read();
    notifyListeners();
  }

  void _changed() {
    _save();
    notifyListeners();
  }

  void _save() => AppStorage.write(doc, {
    'papers': [for (final p in items) p.toJson()],
    'gone': {for (final e in gone.entries) e.key: e.value.toIso8601String()},
    'last': _last,
  });

  void _read() {
    final j = AppStorage.read(doc) ?? const {};
    items
      ..clear()
      ..addAll(papersIn(j));
    gone
      ..clear()
      ..addAll(goneIn(j));
    _last = j['last'] as String? ?? '';
  }

  /// The papers in a `papers.json` (this library's, or a backup's).
  static List<OwnPaper> papersIn(Map<String, Object?> json) => [
    for (final p in (json['papers'] as List?) ?? const [])
      ?OwnPaper.fromJson(p),
  ];

  static Map<String, DateTime> goneIn(Map<String, Object?> json) => {
    for (final e in ((json['gone'] as Map?) ?? const {}).entries)
      if (DateTime.tryParse(e.value as String? ?? '') case final at?)
        e.key as String: at.toUtc(),
  };

  /// Deletes the PDFs of papers removed long ago.
  Future<void> _clearRemoved(List<MapEntry<String, DateTime>> gone) async {
    if (!AppStorage.persistent || AppStorage.readOnly) return;
    final before = DateTime.now().subtract(_keepRemoved);
    for (final e in gone) {
      if (!e.value.isBefore(before) || byUid(e.key) != null) continue;
      try {
        await AppStorage.file(OwnPaper.fileOf(e.key)).delete();
      } on FileSystemException {
        // Already deleted.
      }
    }
  }
}
