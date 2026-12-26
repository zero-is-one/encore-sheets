import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import '../../../core/library/file_hash.dart';
import '../../../core/storage/app_storage.dart';
import '../model/snapshot.dart';

export '../../../core/library/file_hash.dart';

/// Content fingerprints of the library's files (SHA-1), remembered by size
/// and modified time in `sync_files.json` so unchanged files aren't read
/// again.
class Fingerprints {
  Fingerprints._(this._known);

  factory Fingerprints.load() =>
      Fingerprints.fromJson(AppStorage.read(_doc) ?? const {});

  /// As [toJson] wrote them (handed between isolates).
  factory Fingerprints.fromJson(Map<String, Object?> j) {
    return Fingerprints._({
      for (final e in j.entries)
        if (e.value case final Map<Object?, Object?> v)
          e.key: (
            size: v['s'] as int? ?? -1,
            modified: v['m'] as int? ?? -1,
            hash: v['h'] as String? ?? '',
          ),
    });
  }

  static const _doc = 'sync_files';

  final Map<String, ({int size, int modified, String hash})> _known;

  Map<String, Object?> toJson() => {
    for (final e in _known.entries)
      e.key: {'s': e.value.size, 'm': e.value.modified, 'h': e.value.hash},
  };

  /// The fingerprint of library file [relative] ("scores/3.pdf"), or null
  /// when it's missing.
  Future<FileRef?> of(String relative) async {
    final f = AppStorage.file(relative);
    if (!f.existsSync()) return null;
    final stat = f.statSync();
    final modified = stat.modified.millisecondsSinceEpoch;
    final ext = _ext(relative);
    final known = _known[relative];
    if (known != null &&
        known.size == stat.size &&
        known.modified == modified &&
        known.hash.isNotEmpty) {
      return FileRef(hash: known.hash, size: stat.size, ext: ext);
    }
    final hash = await hashFile(f);
    _known[relative] = (size: stat.size, modified: modified, hash: hash);
    return FileRef(hash: hash, size: stat.size, ext: ext);
  }

  /// Has [relative] read again next time.
  void forget(String relative) => _known.remove(relative);

  /// Records that [relative] (just written by sync) has [hash].
  void record(String relative, String hash) {
    final f = AppStorage.file(relative);
    if (!f.existsSync()) return;
    final stat = f.statSync();
    _known[relative] = (
      size: stat.size,
      modified: stat.modified.millisecondsSinceEpoch,
      hash: hash,
    );
  }

  /// Forgets files no longer here (looked for in a background isolate
  /// when there are many) and saves the rest.
  Future<void> save() async {
    final root = AppStorage.root;
    if (root == null) {
      _known.clear();
    } else {
      final paths = {for (final rel in _known.keys) rel: '${root.path}/$rel'};
      final gone = paths.length < 64
          ? _missing(paths)
          : await Isolate.run(() => _missing(paths));
      _known.removeWhere((rel, _) => gone.contains(rel));
    }
    AppStorage.write(_doc, {
      for (final e in _known.entries)
        e.key: {'s': e.value.size, 'm': e.value.modified, 'h': e.value.hash},
    });
  }

  /// The keys of [paths] whose file is missing.
  static Set<String> _missing(Map<String, String> paths) => {
    for (final MapEntry(key: rel, value: path) in paths.entries)
      if (!File(path).existsSync()) rel,
  };

  static String _ext(String path) {
    final name = path.split('/').last;
    final dot = name.lastIndexOf('.');
    return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  }
}
