import 'dart:io';

import 'package:crypto/crypto.dart';

import '../../core/library/library.dart';
import '../../core/models/score.dart';
import '../../core/storage/app_storage.dart';
import 'library_merge.dart';

/// What sync remembers between runs (`sync_state.json`): each item as it
/// was after the last sync (to spot edits the library didn't stamp, such
/// as marks), and the fingerprints of the PDFs (so unchanged ones aren't
/// read again).
class SyncState {
  SyncState._(this.base, this._pdfs);

  factory SyncState.load() {
    final j = AppStorage.read('sync_state') ?? const {};
    return SyncState._(
      {
        for (final e in ((j['base'] as Map?) ?? const {}).entries)
          if (e.value case final Map<Object?, Object?> v)
            e.key as String: (
              key: v['k'] as String? ?? '',
              updatedAt:
                  DateTime.tryParse(v['u'] as String? ?? '') ??
                  DateTime.utc(1970),
            ),
      },
      {
        for (final e in ((j['pdfs'] as Map?) ?? const {}).entries)
          if (e.value case final Map<Object?, Object?> v)
            e.key as String: (
              size: v['size'] as int? ?? -1,
              modified: v['modified'] as int? ?? -1,
              hash: v['hash'] as String? ?? '',
            ),
      },
    );
  }

  final Map<String, SyncBase> base;
  final Map<String, ({int size, int modified, String hash})> _pdfs;

  /// Remembers [m] as the state after this sync.
  void remember(SyncManifest m) {
    base
      ..clear()
      ..addAll({
        for (final i in [...m.scores.values, ...m.setlists.values])
          i.uid: (key: i.contentKey, updatedAt: i.updatedAt),
      });
  }

  void save() => AppStorage.write('sync_state', {
    'base': {
      for (final e in base.entries)
        e.key: {'k': e.value.key, 'u': e.value.updatedAt.toIso8601String()},
    },
    'pdfs': {
      for (final e in _pdfs.entries)
        e.key: {
          'size': e.value.size,
          'modified': e.value.modified,
          'hash': e.value.hash,
        },
    },
  });

  /// A fingerprint of [s]'s PDF: the SHA-1 of the file (cached by size and
  /// time), or the asset's name for a bundled one.
  String? pdfOf(Score s) {
    final path = Library.pathOf(s);
    if (path == null) {
      final f = s.file;
      if (AppStorage.persistent && f != null && !f.startsWith('asset:')) {
        return null; // the file is missing
      }
      return 'asset:${Library.assetOf(s)}';
    }
    final file = File(path);
    final stat = file.statSync();
    final modified = stat.modified.millisecondsSinceEpoch;
    final cached = _pdfs[s.file!];
    if (cached != null &&
        cached.size == stat.size &&
        cached.modified == modified) {
      return cached.hash;
    }
    final hash = sha1.convert(file.readAsBytesSync()).toString();
    _pdfs[s.file!] = (size: stat.size, modified: modified, hash: hash);
    return hash;
  }

  /// Records that library file [file] (just downloaded) has
  /// [fingerprint], so this device reports the same one as the sender.
  void recordPdf(String file, String fingerprint) {
    final f = AppStorage.file(file);
    if (!f.existsSync()) return;
    final stat = f.statSync();
    _pdfs[file] = (
      size: stat.size,
      modified: stat.modified.millisecondsSinceEpoch,
      hash: fingerprint,
    );
  }

  /// Fingerprint of PDF [bytes] (as [pdfOf] gives it).
  static String hashOf(List<int> bytes) => sha1.convert(bytes).toString();
}
