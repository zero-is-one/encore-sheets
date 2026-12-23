import 'dart:convert';
import 'dart:io';

import 'app_storage.dart';

/// A PDF on this device when its library was recovered, and what's known of
/// its score ([pages] null: not counted yet).
typedef DevicePdf = ({
  int id,
  String path,
  String uid,
  String title,
  String composer,
  int? pages,
});

/// A mark in the library folder that comes in with a library put in place
/// of another one (a restore, a recovery), and goes once it has been opened
/// and saved: what a library needs then is done at the next launch when the
/// app is closed before.
class LibraryArrival {
  const LibraryArrival({
    this.aside,
    this.pdfs = const [],
    this.moved = const {},
    this.downloads = false,
    this.since,
  });

  /// Where a recovery keeps what it replaced: a folder in [damaged], beside
  /// the library folder. Null for a restore, which deletes it.
  final String? aside;

  /// The PDFs on this device the recovered library doesn't know: they
  /// become scores of their own.
  final List<DevicePdf> pdfs;

  /// This device's PDFs that come back from [aside] under another name,
  /// their own being another score's in the recovered library.
  final Map<String, String> moved;

  /// The recovered library is the one here before at another time, so the
  /// PDFs a restore was still downloading are its own.
  final bool downloads;

  /// When the library a recovery replaced had taken the place of another
  /// one itself (`LibraryReplaced`), as far as known.
  final DateTime? since;

  static const fileName = 'arrived.json';
  static const damaged = 'damaged';

  static File get _file => AppStorage.file(fileName);

  /// The library in place is yet to be opened for the first time.
  static bool get isHere => AppStorage.persistent && _file.existsSync();

  /// The mark in the library folder [root]; null when there's none.
  static LibraryArrival? read(String root) {
    final f = File('$root/$fileName');
    if (!f.existsSync()) return null;
    try {
      final j = jsonDecode(f.readAsStringSync()) as Map;
      return LibraryArrival(
        aside: j['aside'] as String?,
        moved: ((j['moved'] as Map?) ?? const {}).cast(),
        downloads: j['downloads'] == true,
        since: DateTime.tryParse(j['since'] as String? ?? ''),
        pdfs: [
          for (final p in (j['pdfs'] as List?) ?? const [])
            (
              id: (p as Map)['id'] as int,
              path: p['path'] as String,
              uid: p['uid'] as String,
              title: p['title'] as String,
              composer: p['composer'] as String,
              pages: p['pages'] as int?,
            ),
        ],
      );
    } on Object {
      return const LibraryArrival();
    }
  }

  /// Writes the mark in the folder [dir].
  void write(String dir) => File('$dir/$fileName').writeAsStringSync(
    jsonEncode({
      'aside': ?aside,
      if (moved.isNotEmpty) 'moved': moved,
      if (downloads) 'downloads': true,
      'since': ?since?.toIso8601String(),
      if (pdfs.isNotEmpty)
        'pdfs': [
          for (final p in pdfs)
            {
              'id': p.id,
              'path': p.path,
              'uid': p.uid,
              'title': p.title,
              'composer': p.composer,
              'pages': ?p.pages,
            },
        ],
    }),
    flush: true,
  );

  static void done() {
    try {
      if (_file.existsSync()) _file.deleteSync();
    } on FileSystemException {
      // Done again at the next launch.
    }
  }
}
