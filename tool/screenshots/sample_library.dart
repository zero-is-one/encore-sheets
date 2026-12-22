import 'package:encore_sheets/core/sample_data/sample_library.dart';

/// Made-up setlists: name, folder and how many pieces.
const _setlists = [
  ('Spring Recital', '', 5),
  ('Sunday Morning', '', 7),
  ('Student Showcase', '', 9),
  ('Café Trio', '', 12),
  ('Daily Warm-ups', '', 6),
  ('Garden Party', '', 8),
  ('Lee Wedding', 'Weddings', 11),
  ('Park Wedding', 'Weddings', 9),
];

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
  for (final (name, folder, count) in _setlists) {
    final made = lib.saveSetlist(
      Setlist(
        id: 'new',
        name: name,
        meta: '',
        scoreIds: ids.take(count).toList(),
        folder: folder,
      ),
    );
    if (name == _setlists.first.$1) lib.activeSetlistId = made.id;
  }
  return lib;
}
