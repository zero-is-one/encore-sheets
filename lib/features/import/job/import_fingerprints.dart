import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';

import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../../../core/storage/app_storage.dart';

/// Finds files already in the library. Each import remembers the SHA-1 of
/// what it read (`import-sources.json`: fingerprint → score uid), and a
/// PDF is also matched against library PDFs of the same size, so scores
/// imported before fingerprints were kept are found too. Sizes are
/// measured once per import, and files hashed, in a background isolate.
class ImportFingerprints {
  ImportFingerprints(this.library) {
    final j = AppStorage.read(_doc) ?? const {};
    for (final MapEntry(:key, :value) in j.entries) {
      if (value is String) _uids[key] = value;
    }
  }

  static const _doc = 'import-sources';

  final Library library;
  final Map<String, String> _uids = {};

  /// Library PDFs' sizes (path → bytes, -1: unreadable), measured once.
  Future<Map<String, int>>? _sizes;

  /// Library PDFs' fingerprints, by path, as they're worked out.
  final Map<String, String> _hashes = {};

  /// SHA-1 of [files]' bytes, in order.
  static String of(List<List<int>> files) {
    if (files.length == 1) return sha1.convert(files.single).toString();
    final all = [for (final f in files) ...sha1.convert(f).bytes];
    return sha1.convert(all).toString();
  }

  /// [of], worked out in a background isolate when the files are big.
  static Future<String> ofAsync(List<List<int>> files) async {
    final size = files.fold<int>(0, (n, f) => n + f.length);
    if (size < 256 * 1024) return of(files);
    return Isolate.run(() => of(files));
  }

  /// The score in the library (not in the trash) made from [fingerprint],
  /// as remembered (no files read).
  Score? known(String fingerprint) {
    if (_uids[fingerprint] case final uid?) {
      final s = library.scoreByUid(uid);
      if (s != null && !library.isTrashed(s.id)) return s;
    }
    return null;
  }

  /// The uids of the scores remembered by a fingerprint, [between] and a
  /// name, by fingerprint and name: also of those deleted since.
  Map<String, Map<String, String>> uidsByName(String between) {
    final out = <String, Map<String, String>>{};
    for (final MapEntry(:key, value: uid) in _uids.entries) {
      final at = key.indexOf(between);
      if (at < 0) continue;
      (out[key.substring(0, at)] ??= {})[key.substring(at + between.length)] =
          uid;
    }
    return out;
  }

  /// The uids of the scores remembered as made from something.
  Set<String> get remembered => _uids.values.toSet();

  /// [known], or else the score holding a PDF identical to [pdf] if
  /// given.
  Future<Score?> find(String fingerprint, {List<int>? pdf}) async {
    if (known(fingerprint) case final s?) return s;
    if (pdf == null || !AppStorage.persistent) return null;
    final sizes = await (_sizes ??= _measure());
    for (final s in library.scores) {
      final f = s.file;
      if (s.isItem || f == null || f.startsWith('asset:')) continue;
      final path = AppStorage.file(f).path;
      if (sizes[path] != pdf.length) continue;
      try {
        final hash = _hashes[path] ??= await _hashIn(path);
        if (hash == fingerprint) return s;
      } on Object {
        continue; // missing or unreadable
      }
    }
    return null;
  }

  /// The size of each library PDF, measured in a background isolate.
  Future<Map<String, int>> _measure() {
    final paths = [
      for (final s in library.scores)
        if (s.file case final f? when !s.isItem && !f.startsWith('asset:'))
          AppStorage.file(f).path,
    ];
    return _sizesIn(paths);
  }

  static Future<Map<String, int>> _sizesIn(List<String> paths) => Isolate.run(
    () => {
      for (final p in paths)
        p: () {
          try {
            return File(p).lengthSync();
          } on Object {
            return -1;
          }
        }(),
    },
  );

  static Future<String> _hashIn(String path) =>
      Isolate.run(() => sha1.convert(File(path).readAsBytesSync()).toString());

  /// The pages scores showed when the import looked at them, by uid.
  final Map<String, DocumentVersion> _seen = {};

  /// Remembers which pages [score] shows now, for [movedSince].
  void look(Score score) =>
      _seen[score.uid] = documentVersion(library.byId(score.id));

  /// Whether [score] shows other pages than when it was looked at ([look]).
  bool movedSince(Score score) => switch (_seen[score.uid]) {
    final was? => documentVersion(library.byId(score.id)) != was,
    null => false,
  };

  /// Whether [score]'s PDF is still the one with SHA-1 [sha]: not known,
  /// so no, when the file can't be read.
  Future<bool> stillHolds(Score score, String sha) async {
    look(score);
    final f = score.file;
    if (!AppStorage.persistent || f == null || f.startsWith('asset:')) {
      return true;
    }
    final path = AppStorage.file(f).path;
    try {
      return (_hashes[path] ??= await _hashIn(path)) == sha;
    } on Object {
      return false;
    }
  }

  /// The SHA-1 of the PDF put together from [fingerprint] for [score], when
  /// it was remembered (null: imported before it was).
  String? madePdf(String fingerprint, Score score) =>
      _uids['$fingerprint pdf ${score.uid}'] ??
      // Before several scores could be made from one.
      (_uids[fingerprint] == score.uid ? _uids['$fingerprint pdf'] : null);

  /// Remembers that [score] was made from [fingerprint]; put together from
  /// it, also the SHA-1 of the PDF that [made]. [also]: other names to
  /// find it by, where several scores are made from one fingerprint.
  void remember(
    String fingerprint,
    Score score, {
    String? made,
    List<String> also = const [],
  }) {
    // As saved now: another import may have added its own since.
    if (AppStorage.read(_doc) case final now?) {
      _uids
        ..clear()
        ..addAll({
          for (final MapEntry(:key, :value) in now.entries)
            if (value is String) key: value,
        });
    }
    for (final key in [fingerprint, ...also]) {
      _uids[key] = score.uid;
    }
    if (made != null) {
      _uids['$fingerprint pdf'] = _uids['$fingerprint pdf ${score.uid}'] = made;
    } else {
      _uids.remove('$fingerprint pdf');
    }
    AppStorage.write(_doc, Map.of(_uids));
  }
}
