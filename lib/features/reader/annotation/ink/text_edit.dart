import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../layers/score_layers.dart';
import '../rail/text_look.dart';
import 'ink_json.dart';
import 'ink_model.dart';
import 'ink_page_space.dart';

/// A text note open in the inline editor on page [page]: a new one, or
/// [original] being changed. Typing and style changes go to [draft]; the
/// page gets it in one undo step when the edit ends ([commit]).
class TextEdit extends ChangeNotifier {
  TextEdit._(this._ink, this._page, this._original, this._draft)
    : _home = _page,
      controller = TextEditingController(text: _draft.text) {
    controller
      ..selection = TextSelection.collapsed(offset: _draft.text.length)
      ..addListener(_typed);
  }

  /// A new note, [draft] (empty text, in the Text tool's look).
  TextEdit.create(ScoreInk ink, int page, InkItem draft)
    : this._(ink, page, null, draft);

  /// Note [item] on [page], opened to change, its caret at the end.
  TextEdit.open(ScoreInk ink, int page, InkItem item)
    : this._(ink, page, item, item);

  ScoreInk get ink => _ink;
  ScoreInk _ink;

  /// The page it's on now.
  int get page => _page;
  int _page;

  /// The page undoing the edit goes back to: where [original] is, or for a
  /// new note the one it's on.
  int get home => _original == null ? _page : _home;
  final int _home;

  /// The note as it was before the edit; null for a new one.
  InkItem? get original => _original;
  InkItem? _original;

  final TextEditingController controller;
  final focus = FocusNode(debugLabel: 'text note');

  /// What had the keys before typing began, to hand them back after.
  FocusNode? keysBefore;

  InkItem _draft;

  /// The note as it stands, text and look.
  InkItem get draft => _draft;

  bool get isNew => original == null;

  /// Its look, which the Text tool's options show and change.
  TextLook get look => TextLook.of(_draft);

  /// Gives the note [l]: turning Auto-size off keeps the box it has
  /// now, as a fixed one, or with nothing typed yet, one of the standard
  /// width (it's only a character wide).
  set look(TextLook l) {
    final aspect = ink.aspectOn(page);
    final box = _draft.boundsOn(aspect);
    final keep = _draft.style;
    final widened = !l.autoSize && keep.boxWidth == null && _draft.text.isEmpty;
    final fixed = l.autoSize
        ? null
        : keep.boxWidth != null
        ? (w: keep.boxWidth!, h: keep.boxHeight)
        : widened
        ? (w: TextLook.boxWidth, h: null)
        : (w: box.width * 800, h: box.height * 800 / aspect);
    _redraw(
      _draft.copyWith(
        color: l.color,
        opacity: l.opacity,
        width: l.size,
        style: l.style(boxWidth: fixed?.w, boxHeight: fixed?.h, keep: keep),
      ),
      widened: widened,
    );
  }

  /// The note is being dragged, maybe over another page than [page].
  bool dragging = false;

  /// Moves the note by [by] (page fractions).
  void moveBy(Offset by) => _redraw(_draft.moved(by), anchored: false);

  /// Dragged onto page [page], where it's [item].
  void goTo(int page, InkItem item) {
    _page = page;
    _redraw(item, anchored: false);
  }

  void _typed() {
    if (controller.text == _draft.text) return;
    _redraw(_draft.copyWith(text: controller.text));
  }

  /// Puts [next] in place of the draft. A note fitted to its text, or just
  /// [widened] to a box of the standard width, keeps
  /// the side it grows from where it was: its left edge when left-aligned,
  /// its middle when centred, its right edge when right-aligned.
  void _redraw(InkItem next, {bool anchored = true, bool widened = false}) {
    _draft = anchored ? _anchored(next, widened: widened) : next;
    notifyListeners();
  }

  InkItem _anchored(InkItem next, {bool widened = false}) {
    if ((widened || !next.style.fixedBox) && _draft.points.isNotEmpty) {
      final aspect = ink.aspectOn(page);
      final was = _draft.boundsOn(aspect);
      final now = next.boundsOn(aspect);
      final dx = switch (next.style.align) {
        InkAlign.left => 0.0,
        InkAlign.center => was.center.dx - now.center.dx,
        InkAlign.right => was.right - now.right,
      };
      if (dx != 0) return next.moved(Offset(dx, 0));
    }
    return next;
  }

  /// Ends the edit: an empty note goes (an existing one in an undoable
  /// step), an unchanged one stays as it was, and otherwise the page gets
  /// the note in one step. One removed meanwhile comes back only if it was
  /// changed here. Returns the new note's index on the page, when a new
  /// note was added.
  int? commit() {
    final text = controller.text.trimRight();
    // Spaces typed last took room: without them it stays in its place too.
    var done = _draft.copyWith(text: text);
    if (text != _draft.text) done = _anchored(done);
    // Ended before it was let go: on this page, not off its edge.
    if (dragging) done = inkOnPage([done], ink.aspectOn(page)).single;
    final items = ink.on(home);
    final at = original == null
        ? -1
        : items.indexWhere((i) => identical(i, original));
    final empty = text.trim().isEmpty;
    if (at >= 0) {
      if (empty) {
        ink.setPage(home, [...items]..removeAt(at));
      } else if (page != home) {
        ink.moveAcross(home, [...items]..removeAt(at), page, [
          ...ink.on(page),
          done,
        ]);
      } else if (!_same(done, original!)) {
        ink.setPage(page, [...items]..[at] = done);
      }
      return null;
    }
    if (empty) return null;
    if (original case final was? when _same(done, was)) return null;
    ink.add(page, done);
    return ink.on(page).length - 1;
  }

  /// The page's ink was read again from storage: the note goes on [now].
  /// Another device may have changed or deleted the one being edited: then
  /// what was typed is a note of its own, and an untouched edit is nothing.
  void moveTo(ScoreInk now) {
    if (_original case final was?) {
      // Both as saved: one drawn since the app opened isn't rounded yet.
      final saved = asSaved(was);
      final at = now
          .on(home)
          .where(
            (i) =>
                i.kind == was.kind &&
                i.layer == was.layer &&
                _same(asSaved(i), saved),
          );
      _original = at.firstOrNull;
      if (at.isEmpty && _same(_draft, was)) controller.clear();
    }
    _ink = now;
    keepLayer();
  }

  /// Puts the note on the active layer if its own was deleted.
  void keepLayer() {
    if (ink.layerById(_draft.layer) == null) {
      _draft = _draft.onLayer(ink.activeLayer.id);
    }
  }

  static bool _same(InkItem a, InkItem b) =>
      a.text == b.text &&
      a.color == b.color &&
      a.width == b.width &&
      a.opacity == b.opacity &&
      a.style == b.style &&
      listEquals(a.points, b.points);

  @override
  void dispose() {
    controller.dispose();
    focus.dispose();
    super.dispose();
  }
}
