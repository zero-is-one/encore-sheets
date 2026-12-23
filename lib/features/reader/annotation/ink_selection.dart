import 'dart:ui';

import 'annotation_session.dart';
import 'ink/ink_model.dart';
import 'layers/score_layers.dart';

/// The ink picked up with Select or Stamps ([AnnotationSession.inkSelection]:
/// places in the page's list), and keeping it right as the ink changes.
extension InkSelection on AnnotationSession {
  /// Picks up just-placed ink [placed] on [page] with Select, ready to
  /// move or resize.
  void selectPlaced(int page, Set<int> placed) => update(() {
    tool = AnnotationTool.select;
    printed = false;
    optionsOpen = false;
    onPickColor = null;
    selection = null;
    inkPage = page;
    inkSelection = placed;
  });

  /// Copies [items], chosen on [inkPage], to be pasted.
  void copyInk(List<InkItem> items) => update(() {
    copiedInk = items;
    copiedAspect = inkPage == null ? null : ink?.aspectOn(inkPage!);
  });

  /// Gives the chosen ink color [c]. With [join] it is part of the last
  /// undo step.
  void recolorInkSelection(Color c, {bool join = false}) {
    final (ink, page) = (this.ink, inkPage);
    if (ink == null || page == null) return;
    ink.setPage(page, [
      for (final (n, i) in ink.on(page).indexed)
        inkSelection.contains(n) ? i.recoloured(c) : i,
    ], join: join);
  }

  /// Deletes the chosen ink ([inkSelection] on [inkPage]) as one undoable
  /// step, and clears the selection. Scrolled out of sight since, it's only
  /// let go.
  void deleteInkSelection() {
    final ink = this.ink;
    final page = inkPage;
    if (ink == null || page == null || inkSelection.isEmpty) return;
    dropUnseenSelection();
    if (inkSelection.isEmpty) return;
    ink.setPage(page, [
      for (final (n, i) in ink.on(page).indexed)
        if (!inkSelection.contains(n)) i,
    ]);
    update(() => inkSelection = {});
  }

  /// Leaves [items] on page [page] of [ink] (some were erased), with the
  /// same ink chosen as before, less what went.
  void eraseTo(ScoreInk ink, int page, List<InkItem> items) {
    final before = ink.on(page);
    ink.setPage(page, items);
    if (inkPage == page) keepSelection(before, ink.on(page));
  }

  /// Keeps the same ink chosen after [inkPage]'s ink went from [before] to
  /// [now]: what came or went moves the rest along the list. Moved or
  /// recolored, it keeps its place there.
  void keepSelection(List<InkItem> before, List<InkItem> now) {
    if (inkSelection.isEmpty) return;
    bool sameButChosen() {
      for (final (n, i) in now.indexed) {
        if (!inkSelection.contains(n) && !identical(i, before[n])) return false;
      }
      return true;
    }

    if (now.length == before.length && sameButChosen()) return;
    final chosen = Set<InkItem>.identity()
      ..addAll([
        for (final n in inkSelection)
          if (n < before.length) before[n],
      ]);
    update(
      () => inkSelection = {
        for (final (n, i) in now.indexed)
          if (chosen.contains(i)) n,
      },
    );
  }

  /// Lets go of chosen ink on a page that no longer shows.
  void dropUnseenSelection() {
    final page = inkPage;
    if (page == null || inkSelection.isEmpty) return;
    if (showsPage?.call(page) ?? true) return;
    update(() => inkSelection = {});
  }

  /// Lets go of chosen ink on a layer that no longer shows.
  void dropHiddenSelection() {
    final (ink, page) = (this.ink, inkPage);
    if (ink == null || page == null || inkSelection.isEmpty) return;
    final items = ink.on(page);
    final shown = {
      for (final n in inkSelection)
        if (n < items.length && ink.showsLayer(items[n].layer)) n,
    };
    if (shown.length == inkSelection.length) return;
    update(() => inkSelection = shown);
  }
}
