part of 'reader_screen.dart';

/// Tools that work on the open score's pages.
const _needPdf = {
  ReaderTool.annotate,
  ReaderTool.find,
  ReaderTool.display,
  ReaderTool.actionButtons,
  ReaderTool.crop,
  ReaderTool.rearrange,
  ReaderTool.print,
};

/// A score whose PDF is missing, or still downloading: a notice in place of
/// its pages. The toolbar stays, so the library, Import, Backup and Settings
/// are in reach also when no PDF is here at all.
extension _NoPdf on _ReaderScreenState {
  /// Says that the open score's PDF isn't here, if it isn't.
  bool _saidNoPdf() {
    final score = _score;
    if (!Library.isMissing(score)) return false;
    final l10n = context.l10n;
    _showToast(
      ArrivingScores.has(score)
          ? l10n.scorePdfArrivingTitle(score.title)
          : l10n.scorePdfMissingTitle(score.title),
    );
    return true;
  }

  Widget _withoutPdf(BuildContext context, {required bool arriving}) {
    final safe = MediaQuery.paddingOf(context);
    void openLibrary() => _setChrome(() => _pop = ReaderPop.scores);
    return ListenableBuilder(
      listenable: _chromeTick,
      builder: (context, _) => ReaderKeys(
        bindings: readerShortcuts(
          onAction: _onAction,
          pageTurns: !_cardOpen,
          closes: _cardAction,
          typing: _popTypes,
          onEscape: _escape,
        ),
        child: Focus(
          autofocus: true,
          child: Stack(
            fit: StackFit.expand,
            children: [
              arriving
                  ? ArrivingPdfNotice(score: _score, onOpenLibrary: openLibrary)
                  : MissingPdfNotice(score: _score, onOpenLibrary: openLibrary),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: ReaderTopBar(
                  score: _score,
                  setlist: widget.setlist,
                  setlistSlot: _pieceSlot,
                  openPop: _pop,
                  onPop: (pop) {
                    if (pop == ReaderPop.bookmarks && _saidNoPdf()) return;
                    _pickPop(pop);
                  },
                  onAnnotate: () => _onTool(ReaderTool.annotate),
                  metronome: _practice.metronome,
                  tools: _practice,
                  above: _tabBar(),
                ),
              ),
              Positioned.fill(child: _popovers(null, safe.top)),
              if (_toast case final message?)
                Positioned(
                  top: 70 + safe.top,
                  left: 0,
                  right: 0,
                  child: ReaderToast(message: message),
                ),
              ..._cards(1),
            ],
          ),
        ),
      ),
    );
  }
}
