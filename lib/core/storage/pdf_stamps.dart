import 'dart:io';
import 'dart:isolate';

import 'app_storage.dart';

/// A file of the library was changed or deleted while it was being backed
/// up: what goes in has to be looked at anew.
class LibraryChanged implements Exception {
  const LibraryChanged(this.path);

  final String path;

  @override
  String toString() => 'LibraryChanged: $path changed during the backup';
}

/// The size and date of the library's PDFs, noted before its database is
/// copied: one replaced since doesn't go with the marks in that copy.
class PdfStamps {
  const PdfStamps._(this._root, this._of);

  final String _root;

  /// By path in the library folder ("scores/3.pdf").
  final Map<String, (int, DateTime)> _of;

  static Future<PdfStamps> take() async {
    final root = AppStorage.root!.path;
    return PdfStamps._(root, await _list(root));
  }

  static Future<Map<String, (int, DateTime)>> _list(String root) =>
      Isolate.run(() {
        final dir = Directory('$root/scores');
        return {
          if (dir.existsSync())
            for (final e in dir.listSync())
              if (e is File && e.path.toLowerCase().endsWith('.pdf'))
                'scores/${e.uri.pathSegments.last}': _stamp(e.statSync()),
        };
      });

  static (int, DateTime) _stamp(FileStat s) => (s.size, s.modified);

  /// Throws a [LibraryChanged] when [stat], of the file [path] now, isn't
  /// the one noted. (A PDF added since goes with nothing yet.)
  void check(String path, FileStat stat) {
    final was = _of[path];
    if (was != null && was != _stamp(stat)) throw LibraryChanged(path);
  }

  /// Throws a [LibraryChanged] when a PDF was replaced or deleted since.
  Future<void> checkAll() async {
    final now = await _list(_root);
    for (final MapEntry(key: path, value: was) in _of.entries) {
      if (now[path] != was) throw LibraryChanged(path);
    }
  }
}
