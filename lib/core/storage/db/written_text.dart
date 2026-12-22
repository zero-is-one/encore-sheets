part of 'docs_db.dart';

/// Words typed on a page: the score, the 0-based page, the id of the layer
/// they're on and the text.
typedef TypedText = ({int scoreId, int page, int layer, String text});

/// Reading what's written in every score at once, for search: only the rows
/// that hold words, never the strokes beside them.
extension WrittenText on DocsDb {
  /// The text typed on every score's pages.
  List<TypedText> typedTexts() => [
    for (final r in _db.select(
      "SELECT p.score_id, p.page, json_extract(i.value, '\$.t') AS t, "
      "json_extract(i.value, '\$.l') AS l "
      'FROM ink_pages p, json_each(p.json) i '
      "WHERE instr(p.json, '\"k\":\"text\"') > 0 "
      "AND json_extract(i.value, '\$.k') = 'text' "
      'ORDER BY p.score_id, p.page, i.id',
    ))
      if (r['t'] case final String text)
        (
          scoreId: r['score_id'] as int,
          page: r['page'] as int,
          layer: r['l'] as int? ?? 0,
          text: text,
        ),
  ];

  /// The marks of every score that has bookmarks, practice notes or a
  /// button with a note, by its id.
  Map<int, Map<String, Object?>> writtenMarks() => {
    for (final r in _db.select(
      "SELECT score_id, json FROM score_docs WHERE kind = 'marks' "
      "AND (instr(json, '\"bookmarks\":[{') > 0 "
      "OR instr(json, '\"notes\":[{') > 0 "
      "OR instr(json, '\"action\":\"note\"') > 0)",
    ))
      r['score_id'] as int: ?DocsDb._decode(r),
  };
}
