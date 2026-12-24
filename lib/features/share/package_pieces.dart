import '../../core/library/library.dart';
import '../../core/models/score.dart';
import '../reader/annotation/ink/ink_model.dart';
import '../reader/annotation/layers/score_layers.dart';
import '../reader/marks/bookmark_items.dart';
import '../reader/marks/button_score.dart';
import '../reader/marks/score_marks.dart';
import '../reader/marks/score_marks_json.dart';

/// What's a piece's own in a book's package, by its bookmark's number among
/// the book's: its details, ink and marks. In a file of its own there, which
/// app versions from before it leave alone. [notes]: a copy to keep, with its
/// practice notes and what's on pages it no longer shows.
Map<String, Object?> packPieces(Score book, {bool notes = false}) => {
  for (final (i, b) in ScoreMarks.of(book.id).bookmarks.indexed)
    if (b.ownItem)
      if (liveItemOf(b) case final piece?)
        '$i': {
          'score': piece.toJson(),
          'ink': ScoreInk.of(piece.id)
              .toShare(pages: notes ? null : piece.pages),
          'marks': _marksOf(piece, notes: notes),
        },
};

Map<String, Object?> _marksOf(Score piece, {required bool notes}) {
  final marks = marksToJson(ScoreMarks.of(piece.id));
  if (!notes) {
    clipMarks(marks, piece.pages);
    marks.remove('notes');
  }
  return marks;
}

/// The pieces made here from a package's bookmarks, each with what the
/// package has of its own ([packPieces]).
typedef UnpackedPieces = List<(Score, Map<String, Object?>)>;

/// The pieces of [bookmarks] (a new book's, as the package lists them) that
/// [packed] has something of. A file from before pieces were packed has
/// nothing: they stay copies of the book's ink and marks.
UnpackedPieces unpackPieces(
  List<Bookmark> bookmarks,
  Map<String, Object?> packed,
) => [
  for (final (i, b) in bookmarks.indexed)
    if (packed['$i'] case final Map<Object?, Object?> own)
      if (liveItemOf(b) case final piece?) (piece, own.cast()),
];

/// The uid [own], a piece's part of a package, had where it was made.
String packedUid(Map<String, Object?> own) =>
    (own['score'] as Map?)?['uid'] as String? ?? '';

/// Puts each of [pieces]' own details, ink and marks on it. [here] gives
/// the uid a score of the package has in this library.
void fillPieces(UnpackedPieces pieces, String Function(String uid) here) {
  final library = Library.shared;
  for (final (piece, own) in pieces) {
    Map<String, Object?> part(String key) =>
        ((own[key] as Map?) ?? const {}).cast();
    final meta = Score.fromJson({'id': 0, ...part('score')});
    library.update(
      library
          .byId(piece.id)
          .copyWith(
            composer: meta.composer,
            era: meta.era,
            tags: meta.tags,
            rating: meta.rating,
            difficulty: meta.difficulty,
            keySignature: meta.keySignature,
            seconds: meta.seconds,
          ),
    );
    ScoreInk.of(piece.id).readPackage(part('ink'));
    ScoreMarks.of(piece.id)
      ..copyFrom(
        marksFromJson(piece.id, renameButtonScores(part('marks'), here)),
      )
      ..changed();
  }
}
