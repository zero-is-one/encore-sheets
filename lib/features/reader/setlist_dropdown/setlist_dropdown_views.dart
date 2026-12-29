part of 'setlist_dropdown.dart';

/// The dropdown's two views, the setlist and the open score, and the
/// setlist's bottom bar.
extension _Views on _SetlistDropdownState {
  /// The open score; null once it's gone from the library.
  Score? get _openScore => Library.shared.tryById(_openId);

  Widget _tabs() => TitleMenuTabs(
    onScore: _onScore,
    onChange: (s) => _update(() => _onScore = s),
  );

  /// The menu of the score being read, in the setlist's place.
  Widget _scoreView(Score score, Size size) => Align(
    alignment: Alignment.topLeft,
    heightFactor: 1,
    child: SizedBox(
      width: size.width,
      child: Align(
        alignment: Alignment.topCenter,
        heightFactor: 1,
        child: ScoreDropdown(
          key: ValueKey(score.id),
          score: score,
          top: widget.top,
          inSetlist: (
            id: _setlist.id,
            tabs: _tabs(),
            onShow: () => _update(() => _onScore = false),
            onRemove: _canRearrange && _openSlot >= 0
                ? () => _remove([_openSlot])
                : null,
            onDelete: () => _delete(score.id),
          ),
          onEdit: () => widget.onEditScore(score),
          onShare: () => unawaited(shareScoreFromList(context, score)),
          onNewTab: switch (widget.onNewTab) {
            final open? => () => open(score),
            null => null,
          },
          onNewWindow: switch (widget.onNewWindow) {
            final open? => () => open(score, 0),
            null => null,
          },
          onEditSetlist: widget.onEditSetlist,
          onDismiss: widget.onDismiss,
        ),
      ),
    ),
  );

  /// Previous / Next with how far along the setlist is ([progress]), or in
  /// select mode the bar of actions (once a piece is selected).
  Widget? _footer(List<SetlistPiece> all, int open, {required bool progress}) {
    final selected = _selected;
    if (selected != null) {
      if (selected.isEmpty) return null;
      return SetlistPieceSelectBar(
        onMove: (r) => _update(
          () => _menu = (
            anchor: r,
            kind: ScoresMenuKind.actions,
            scoreIds: const [],
            slot: -1,
            move: true,
          ),
        ),
        onAddTo: (r) => _update(
          () => _menu = (
            anchor: r,
            kind: ScoresMenuKind.addTo,
            scoreIds: [for (final s in selected) _setlist.scoreIds[s]],
            slot: -1,
            move: false,
          ),
        ),
        onEdit: () => _update(() => _editing = true),
        onRemove: () => _remove(selected),
      );
    }
    if (open < 0) return null;
    // Past pieces whose PDF is missing, as page turns go.
    bool there(SetlistPiece p) => !Library.isMissing(p.score);
    final previous = all.take(open).where(there).lastOrNull;
    final next = all.skip(open + 1).where(there).firstOrNull;
    return SetlistStepBar(
      progress: progress
          ? SetlistProgressBar(count: all.length, index: open)
          : null,
      nextTitle: next?.score.title,
      onPrevious: previous == null ? null : () => _go(previous.slot),
      onNext: next == null ? null : () => _go(next.slot),
    );
  }
}
