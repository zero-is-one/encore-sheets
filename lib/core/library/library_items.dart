part of 'library.dart';

/// Items: pieces inside another score's PDF, made from its bookmarks (a
/// song in a fake book, a movement of a suite). Each is a score of its own
/// with its own details, so it shows in the list, search and setlists, but
/// it has no PDF: it shows pages [Score.from]–[Score.to] of its parent's.
extension LibraryItems on Library {
  /// The score whose PDF item [s] shows (null: not an item, or the parent
  /// is gone).
  Score? parentOf(Score s) => s.isItem ? scoreByUid(s.parent) : null;

  /// The items made from [s]'s bookmarks, in page order.
  List<Score> itemsOf(Score s) => [
    for (final x in _scores)
      if (x.isItem && x.parent == s.uid) x,
  ]..sort((a, b) => a.from.compareTo(b.from));

  /// The items made from [s]'s bookmarks that are in the Trash.
  List<Score> trashedItemsOf(Score s) => [
    for (final t in _trash)
      if (t.score.isItem && t.score.parent == s.uid) t.score,
  ];

  /// Puts [items] in place in the Trash, where they stay: which pages they
  /// show was changed, or what's on those. Dated now, so once recovered
  /// they sync as they are here.
  void updateTrashedItems(List<Score> items) {
    if (items.isEmpty) return;
    final byId = {for (final s in items) s.id: s};
    final now = DateTime.now();
    for (final (i, t) in _trash.indexed.toList()) {
      final s = byId[t.score.id];
      if (s == null) continue;
      _trash[i] = (
        score: s.stamped(const [
          ScoreSection.document,
          ScoreSection.details,
          ScoreSection.annotations,
          ScoreSection.audio,
        ], now),
        deletedAt: t.deletedAt,
        arrivedAt: t.arrivedAt,
      );
      Library.documentChanged?.call(s.id);
    }
    _changed();
  }

  /// Adds an item showing pages [from]–[to] (0-based) of [parent], named
  /// [title]. It starts with the parent's composer, genre, tags and
  /// libraries. Returns it.
  Score addItem(
    Score parent, {
    required String title,
    required int from,
    required int to,
  }) {
    final item = Score(
      id: nextScoreId,
      title: title,
      composer: parent.composer,
      era: parent.era,
      tags: parent.tags,
      libraries: parent.libraries,
      pages: to - from + 1,
      addedAt: DateTime.now(),
      parent: parent.uid,
      from: from,
      to: to,
    );
    add(item);
    return _scores.first;
  }
}

/// Which pages of which PDF a score shows ([documentVersion]).
typedef DocumentVersion = ({int revision, int from, int to});

/// Equal from one look to the next while [s] shows the same pages: its
/// PDF's revision (its parent's for an item) and, for an item, which pages
/// of it. Goes with the score's id in the key of anything worked out from
/// its PDF while the app runs.
DocumentVersion documentVersion(Score s) => (
  revision: Library.revisionOf(Library.shared.parentOf(s)?.id ?? s.id),
  from: s.from,
  to: s.to,
);

/// [documentVersion] for what's kept from one run to the next: when [s]'s
/// PDF last changed, and for an item, when its parent's did.
String documentDate(Score s) => [
  for (final x in [s, ?Library.shared.parentOf(s)])
    x.editedAt(ScoreSection.document).toIso8601String(),
].join(' ');

/// The library file of [s]'s PDF: its own, or its parent's for an item.
String? _fileOf(Score s) =>
    s.isItem ? Library.shared.scoreByUid(s.parent)?.file : s.file;
