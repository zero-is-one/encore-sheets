part of 'reader_screen.dart';

extension _ReaderFind on _ReaderScreenState {
  (int, DocumentVersion) _indexKey(Score score) =>
      (score.id, documentVersion(score));

  void _indexScores(PdfDocument document) {
    final pieces = _pieces;
    final all = pieces != null && _pieceIndex >= 0 && _entire;
    // A piece's pages may change while Find is open.
    final key = (
      all,
      all ? Object.hashAll(pieces.scores.map(_indexKey)) : document,
    );
    if (_indexing == key) return;
    _indexing = key;
    final generation = ++_searchGeneration;
    bool cancelled() =>
        !mounted || !_finding || generation != _searchGeneration;
    Future<void> index() async {
      final first = _pieceIndex;
      for (final i in [
        first,
        if (all)
          for (var j = 0; j < pieces.scores.length; j++)
            if (j != first) j,
      ]) {
        if (cancelled()) return;
        final score = i < 0 ? _current : pieces!.scores[i];
        final id = _indexKey(score);
        if (_indices.containsKey(id)) continue;
        Future<ScoreTextIndex> extract(PdfDocument doc) =>
            ScoreTextIndex.read(doc, cancelled: cancelled);
        final text = i < 0
            ? await extract(document)
            : await pieces!.use(i, extract);
        if (cancelled()) return;
        if (text != null) {
          _indices[id] = text;
          _chromeTick.value++;
        }
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
    }

    unawaited(index());
  }

  List<FindHit> _findMatches(String query) {
    if (query.trim().isEmpty) return [];
    final pieces = _pieces;
    if (pieces == null || _pieceIndex < 0 || !_entire) {
      return findInScore(
        query,
        _marks,
        ink: _ink,
        pages: pagesOfPiece(_score),
        text: _indices[_indexKey(_current)],
      );
    }
    return [
      for (final (i, score) in pieces.scores.indexed)
        if (!pieces.failed(i) && _indices.containsKey(_indexKey(score)))
          ...findInScore(
            query,
            ScoreMarks.of(score.id),
            text: _indices[_indexKey(score)],
            ink: ScoreInk.of(score.id),
            pages: pagesOfPiece(Library.shared.tryById(score.id) ?? score),
            piece: i,
            title: score.title,
          ),
    ];
  }

  void _showMatch(FindHit hit) {
    final i = hit.piece;
    if (i == null || i == _pieceIndex) {
      _goTo(hit.page);
    } else {
      _openPiece(
        i,
        page: hit.page,
        direction: i > _pieceIndex ? 1 : -1,
        controls: _controls,
      );
    }
    _update(() => _hit = hit);
  }
}
