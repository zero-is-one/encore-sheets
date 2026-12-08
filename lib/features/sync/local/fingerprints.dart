import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';

import '../../../core/storage/app_storage.dart';
import '../model/snapshot.dart';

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

  /// The remembered fingerprint of [relative], if the file hasn't changed
  /// since (no reading).
  FileRef? cached(String relative) {
    final known = _known[relative];
    final f = AppStorage.file(relative);
    if (known == null || known.hash.isEmpty || !f.existsSync()) return null;
    final stat = f.statSync();
    if (stat.size != known.size ||
        stat.modified.millisecondsSinceEpoch != known.modified) {
      return null;
    }
    return FileRef(hash: known.hash, size: known.size, ext: _ext(relative));
  }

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

  void save() {
    final root = AppStorage.root;
    _known.removeWhere(
      (rel, _) => root == null || !AppStorage.file(rel).existsSync(),
    );
    AppStorage.write(_doc, {
      for (final e in _known.entries)
        e.key: {'s': e.value.size, 'm': e.value.modified, 'h': e.value.hash},
    });
  }

  static String _ext(String path) {
    final name = path.split('/').last;
    final dot = name.lastIndexOf('.');
    return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  }
}

/// SHA-1 of [f], read as a stream (large files never sit in memory whole).
Future<String> hashFile(File f) async =>
    (await sha1.bind(f.openRead()).first).toString();

/// SHA-1 of [bytes].
String hashBytes(List<int> bytes) => sha1.convert(bytes).toString();
