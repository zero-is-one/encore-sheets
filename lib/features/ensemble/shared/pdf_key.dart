import 'dart:io';

import 'package:flutter/services.dart';

import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../../sync/local/fingerprints.dart';

/// What tells whether two devices have the same music: the fingerprint of
/// the PDF, and for an item (a piece inside a bigger PDF) also which pages
/// of it. The title, the markings and how the copy got there don't matter.
abstract final class PdfKey {
  static final _known =
      <String, ({int size, DateTime modified, String hash})>{};

  /// [s]'s key, or null when its PDF can't be read. Reads the file the
  /// first time; after that only if it changed.
  static Future<String?> of(Score s) async {
    if (Library.isMissing(s)) return null;
    final hash = await _hashOf(s);
    if (hash == null) return null;
    return s.isItem ? '$hash:${s.from}-${s.to}' : hash;
  }

  static Future<String?> _hashOf(Score s) async {
    try {
      final path = Library.pathOf(s);
      if (path == null) {
        final asset = Library.assetOf(s);
        final had = _known[asset];
        if (had != null) return had.hash;
        final data = await rootBundle.load(asset);
        final hash = hashBytes(Uint8List.sublistView(data));
        _known[asset] = (size: 0, modified: DateTime(0), hash: hash);
        return hash;
      }
      final f = File(path);
      final stat = f.statSync();
      final had = _known[path];
      if (had != null &&
          had.size == stat.size &&
          had.modified == stat.modified) {
        return had.hash;
      }
      final hash = await hashFile(f);
      _known[path] = (size: stat.size, modified: stat.modified, hash: hash);
      return hash;
    } on Object {
      return null;
    }
  }
}
