import 'package:crypto/crypto.dart';

import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../../../core/storage/app_storage.dart';

/// Finds files already in the library. Each import remembers the SHA-1 of
/// what it read (`import-sources.json`: fingerprint → score uid), and a
/// PDF is also matched against library PDFs of the same size, so scores
/// imported before fingerprints were kept are found too.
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

  /// SHA-1 of [files]' bytes, in order.
  static String of(List<List<int>> files) {
    if (files.length == 1) return sha1.convert(files.single).toString();
    final all = [for (final f in files) ...sha1.convert(f).bytes];
    return sha1.convert(all).toString();
  }

  /// The score in the library (not in the trash) made from [fingerprint],
  /// or holding a PDF identical to [pdf] if given.
  Score? find(String fingerprint, {List<int>? pdf}) {
    if (_uids[fingerprint] case final uid?) {
      final s = library.scoreByUid(uid);
      if (s != null && !library.isTrashed(s.id)) return s;
    }
    if (pdf == null || !AppStorage.persistent) return null;
    for (final s in library.scores) {
      final f = s.file;
      if (s.isItem || f == null || f.startsWith('asset:')) continue;
      final file = AppStorage.file(f);
      try {
        if (file.lengthSync() != pdf.length) continue;
        if (sha1.convert(file.readAsBytesSync()).toString() == fingerprint) {
          return s;
        }
      } on Object {
        continue; // missing or unreadable
      }
    }
    return null;
  }

  /// Remembers that [score] was made from [fingerprint].
  void remember(String fingerprint, Score score) {
    _uids[fingerprint] = score.uid;
    AppStorage.write(_doc, Map.of(_uids));
  }
}
