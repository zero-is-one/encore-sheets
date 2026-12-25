part of 'reader_screen.dart';

/// A Note button's card in [ReaderScreen]: opening it beside the button,
/// closing it, and going on to change it.
extension _ButtonNotes on _ReaderScreenState {
  void _openNote(PageButton b) {
    if (_noteHidden) return;
    if (b.value.trim().isEmpty) {
      return _showToast(context.l10n.marksNoNoteText);
    }
    // Moved on into another piece to run it: once its page stops sliding.
    _whenPageStill(() {
      if (!mounted || !_marks.buttons.contains(b)) return;
      if (_askFirst(() => _openNote(b))) return;
      _setChrome(() {
        _pop = null;
        _note = (button: b, at: _buttonRect(b));
      });
    });
  }

  void _closeNote() {
    if (_note != null) _setChrome(() => _note = null);
  }

  /// Something else has the page: no note over it.
  bool get _noteHidden =>
      _annotating ||
      _editor != null ||
      _crop != null ||
      _finding ||
      _display ||
      _cardOpen;

  /// The open note. One that something else opened over is done with, so it
  /// doesn't come back after.
  Widget? _noteCard() {
    final note = _note;
    if (note == null) return null;
    if (_noteHidden || _pop != null || !_marks.buttons.contains(note.button)) {
      _note = null;
      return null;
    }
    final b = note.button;
    final canEdit =
        !_session.performing &&
        !WindowMode.scoreWindow &&
        !Restrictions.shared.locksTool(LockedTool.actionButtons);
    return Positioned.fill(
      child: NoteCardLayer(
        key: ObjectKey(b),
        title: b.label.trim().isEmpty ? b.action.label(context.l10n) : b.label,
        text: b.value.trim(),
        at: note.at,
        locate: () => _buttonRect(b),
        onClose: _closeNote,
        onEdit: canEdit
            ? () => _openActionButtons(
                select: b,
                beside: _buttonRect(b)?.center,
                write: true,
              )
            : null,
      ),
    );
  }

  /// Where [b] shows in the page view (which the controls cover exactly),
  /// zoomed and scrolled as it is; null when it isn't on screen. Looks
  /// through the page view's widgets for the button's [MarkChip].
  Rect? _buttonRect(PageButton b) {
    final view = _view.currentContext;
    final area = view?.findRenderObject();
    if (view == null || area is! RenderBox || !area.hasSize) return null;
    final key = ObjectKey(b);
    Rect? found;
    void visit(Element e) {
      if (found != null) return;
      if (e.widget.key != key) return e.visitChildren(visit);
      final box = e.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;
      final r = MatrixUtils.transformRect(
        box.getTransformTo(area),
        Offset.zero & box.size,
      );
      if (r.overlaps(Offset.zero & area.size)) found = r;
    }

    (view as Element).visitChildren(visit);
    return found;
  }
}
