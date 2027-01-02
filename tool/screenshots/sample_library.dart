import 'package:encore_sheets/core/sample_data/sample_library.dart';

import 'words.dart';

/// How many pieces each of [Words.setlists] has.
const _counts = [5, 7, 9, 12, 6, 8, 11, 9];

/// Only old music: the store shows these titles to everyone.
const _tooNew = 16;

/// The library every picture shows.
Library screenshotLibrary() {
  final lib = Library.sample();
  final ids = [
    2,
    1,
    for (final s in lib.scores)
      if (s.id > 2 && s.id != _tooNew) s.id,
  ];
  lib.deleteSetlists([for (final l in lib.setlists) l.id]);
  lib.trashScores([_tooNew]);
  for (final (i, count) in _counts.indexed) {
    final made = lib.saveSetlist(
      Setlist(
        id: 'new',
        name: words.setlists[i],
        meta: '',
        scoreIds: ids.take(count).toList(),
        folder: i >= _counts.length - 2 ? words.weddings : '',
      ),
    );
    if (i == 0) lib.activeSetlistId = made.id;
  }
  return lib;
}
