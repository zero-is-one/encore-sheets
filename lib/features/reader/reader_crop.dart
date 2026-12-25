part of 'reader_screen.dart';

/// Crop ended by something other than its own buttons: what was changed is
/// saved.
extension _CropKept on _ReaderScreenState {
  /// Moving on to another piece with Crop open, or Crop locking: the pages
  /// whose box or angle was changed here are saved, as their own score's.
  /// With All pages chosen, every page gets the box being edited.
  void _saveCropEdits(CropDraft c) {
    if (_putCropEdits(c)) _marks.changed();
  }

  /// [_saveCropEdits] before saying so: whether anything changed.
  bool _putCropEdits(CropDraft c) {
    if (_cropOutdated(c)) return false;
    if (c.scope == 1) {
      _saveCropToAll(c, _shownDocument?.pages.length ?? _score.pages);
      return true;
    }
    final edited = c.edited;
    for (final p in edited) {
      _saveCrop(_marks, p, c.boxes[p]!);
    }
    return edited.isNotEmpty;
  }

  /// Shuts Crop from outside (it locked, the app is closing, a link):
  /// what was changed is saved.
  Future<bool>? _finishCrop() {
    final c = _crop;
    if (c == null) return null;
    _saveCropEdits(c);
    _update(() => _crop = null);
    // Its bar and handles listen to it until the next build.
    WidgetsBinding.instance.addPostFrameCallback((_) => c.dispose());
    return null;
  }

  /// Another reader has taken this one's place with Crop open.
  void _keepCrop() {
    final c = _crop;
    // Its listeners can't build while the tree is taken down.
    if (c != null && _putCropEdits(c)) scheduleMicrotask(_marks.changed);
  }
}
