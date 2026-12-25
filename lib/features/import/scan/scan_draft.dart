import 'dart:typed_data';
import 'dart:ui';

import '../../../core/storage/draft_folder.dart';
import 'scan_models.dart';

/// The photos of a scan not saved yet, on disk ([DraftFolder]): each as it
/// comes in, and what was done with them when the app is hidden.
class ScanDraft {
  final _folder = DraftFolder('scan');

  /// How many of the session's photos are kept.
  int _kept = 0;

  /// Keeps [s] as it is now; without pages, nothing.
  Future<void> keep(ScanSession s) async {
    if (s.count == 0) return clear();
    final writes = <Future<void>>[];
    for (; _kept < s.photos.length; _kept++) {
      writes.add(_folder.putFile('$_kept', s.photos[_kept]));
    }
    writes.add(
      _folder.put({
        'name': s.name,
        'contrast': s.contrast,
        'blackAndWhite': s.blackAndWhite,
        'pages': [
          for (final p in s.pages)
            {
              'photo': p.sourcePage,
              'aspect': p.aspect,
              'turns': p.quarterTurns,
              'corners': [
                for (final c in p.corners) [c.dx, c.dy],
              ],
            },
        ],
      }),
    );
    await Future.wait(writes);
  }

  Future<void> clear() {
    _kept = 0;
    return _folder.clear();
  }

  /// The scan left unsaved: null when there's none. [putBack] puts it in a
  /// session with nothing in it yet.
  Future<Map<String, Object?>?> read() => _folder.read();

  Future<void> putBack(Map<String, Object?> draft, ScanSession s) async {
    final photos = <Uint8List>[];
    final pages = <ScanPage>[];
    for (final p in (draft['pages']! as List).cast<Map<String, Object?>>()) {
      final n = p['photo']! as int;
      final bytes = await _folder.readFile('${n - 1}');
      if (bytes == null) continue;
      // In its place: a page says which photo it is by number.
      while (photos.length < n) {
        photos.add(Uint8List(0));
      }
      photos[n - 1] = bytes;
      pages.add(
        ScanPage(
            id: pages.length + 1,
            sourcePage: n,
            aspect: (p['aspect']! as num).toDouble(),
          )
          ..quarterTurns = p['turns']! as int
          ..corners.setAll(0, [
            for (final c in (p['corners']! as List).cast<List<Object?>>())
              Offset((c[0]! as num).toDouble(), (c[1]! as num).toDouble()),
          ]),
      );
    }
    _kept = photos.length;
    s.putBack(
      photos,
      pages,
      name: draft['name']! as String,
      contrast: (draft['contrast']! as num).toDouble(),
      blackAndWhite: draft['blackAndWhite']! as bool,
    );
  }
}
