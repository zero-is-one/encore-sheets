part of 'reader_screen.dart';

/// The setlist being read was changed: its running order, from the title
/// dropdown, the setlist editor, a score's details, "Add to setlist", Undo
/// or sync. The pages go on in the new order, in place, so the page,
/// marking up, audio and Perform stay as they were.
extension _SetlistEdits on _ReaderScreenState {
  /// The order to read now and the open piece's slot in it, when that isn't
  /// the one being read, or a piece went to the Trash. An open piece taken
  /// out of the setlist keeps its place, after the piece it followed, until
  /// the reader moves on from it; so does one that's in the Trash now.
  ({Setlist setlist, int slot})? _editedOrder() {
    final was = _setlist;
    if (was == null) return null;
    final id = _current.id;
    final saved = Library.shared.setlistById(was.id);
    // The setlist or the score is gone: it reads on as it was.
    if (saved == null || Library.shared.tryById(id) == null) return null;
    final edited = _setlistEditedSlot ?? -1;
    final here = _pieceSlot;
    var slot =
        edited >= 0 &&
            edited < saved.scoreIds.length &&
            saved.scoreIds[edited] == id
        ? edited
        : saved.slotFrom(was, here);
    var now = saved;
    if (slot < 0) {
      slot = saved.slotAfter(was, here < 0 ? _slot ?? 0 : here);
      now = saved.copyWith(scoreIds: [...saved.scoreIds]..insert(slot, id));
    }
    final same =
        now.sameOrderAs(was) && !(_pieces?.holdsTrashed(open: here) ?? false);
    return same ? null : (setlist: now, slot: slot);
  }

  /// The title dropdown, a card (Share, a score's details) and a screen in
  /// front (the setlist editor) are left to finish first.
  bool get _mayReadOrder =>
      _pop != ReaderPop.info && _toolCard == null && _details == null && _onTop;

  void _readEditedSetlist() {
    if (!mounted || !_mayReadOrder) return;
    final edited = _editedOrder();
    if (edited == null) {
      _setlistEditedSlot = null;
      return;
    }
    if (_holdsOrder) {
      _arrivals ??= _arrivalsSoon();
      return;
    }
    final was = _pieces;
    final (:setlist, :slot) = edited;
    _update(() {
      _setlistEditedSlot = null;
      _setlist = setlist;
      _slot = slot;
      final now = _pieces = _openSetlist(setlist, slot: slot);
      _pieceIndex = _indexIn(now, slot: slot);
      // The piece the Back pill goes to may be gone.
      if (_backPiece != null) {
        _backPiece = null;
        _backTo = null;
      }
    });
    if (was != null) {
      was.removeListener(_piecesOpened);
      // Not before this frame lets go of its documents.
      WidgetsBinding.instance.addPostFrameCallback((_) => was.dispose());
    }
    if (_tab case final tab? when tab.scoreId == _current.id) tab.slot = slot;
    final library = Library.shared;
    if (library.activeSetlistId == setlist.id &&
        library.activePosition != slot + 1) {
      library.play(setlist.id, slot + 1);
    }
  }
}
