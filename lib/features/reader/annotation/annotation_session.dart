import 'package:material_ui/material_ui.dart';

import '../../../core/theme/ink_colors.dart';
import '../marks/score_marks.dart';
import 'drawing_presets.dart';
import 'ink/ink_carry.dart';
import 'ink/ink_model.dart';
import 'ink/ink_paint_parts.dart';
import 'ink/page_touches.dart';
import 'ink/text_edit.dart';
import 'ink_selection.dart';
import 'layers/score_layers.dart';
import 'page_scales.dart';
import 'rail/shape_look.dart';
import 'rail/tool_settings.dart';
import 'ruler/ruler_guide.dart';
import 'shape_kind.dart';

export 'ink_selection.dart';
export 'shape_kind.dart';

/// The bar's three quick colors.
const quickColors = <Color>[InkColors.black, InkColors.red, InkColors.blue];

/// Drawing tools. Which sit on the rail is the user's choice
/// (`RailPrefs.tools`); the rest are in the More menu. [pencil] draws with
/// the saved pen in hand; on the rail it is the rack of saved pens.
enum AnnotationTool { pencil, eraser, stamps, shapes, text, select }

/// A rectangle on a page, in page fractions. Pages are 0-based.
typedef PageRect = ({int page, Rect rect});

/// The state of one annotation session in the reader: the tool, what the
/// rail's panels show, and work in progress on the page (a
/// selection box, copied printed music or ink), and the pen. Pens are
/// app-wide and saved with the preferences; for layers see `ScoreLayers`.
class AnnotationSession extends ChangeNotifier {
  AnnotationSession() {
    _hand = before = (tool, pen);
    _live.add(this);
  }

  static final _live = <AnnotationSession>{};

  /// Score [id]'s ink was changed by something other than the page being
  /// marked up (an AI assistant): what was picked up there is let go, as
  /// it's known by its place among the page's ink.
  static void inkEditedElsewhere(int id) {
    for (final s in [..._live]) {
      if (s.ink?.id != id || s.inkSelection.isEmpty) continue;
      s.update(() => s.inkSelection = {});
    }
  }

  /// Ends the notes being typed on the scores [ids]: their pages or ink are
  /// about to change, and the notes are to go along.
  static void finishTyping(Set<int> ids) {
    for (final s in [..._live]) {
      if (ids.contains(s.textEdit?.ink.id)) s.finishText(select: false);
    }
  }

  @override
  void dispose() {
    _live.remove(this);
    takeBackCut();
    super.dispose();
  }

  AnnotationTool tool = AnnotationTool.pencil;

  /// The tool and pen in hand, and the ones in hand before those (what a
  /// double-tap set to the previous tool goes back to).
  late (AnnotationTool, NamedPreset) _hand;
  late (AnnotationTool, NamedPreset) before;

  /// The fingers on the pages being marked up, all their canvases'.
  final touches = PageTouches();

  /// A stylus is on the page, drawing: a squeeze then changes nothing.
  bool stylusDown = false;

  /// Select picks printed music instead of ink.
  bool printed = false;

  /// The Layers popover is open beside the rail.
  bool layersOpen = false;

  /// The chosen tool's options are showing beside the rail (tap the
  /// chosen tool again to show or hide them).
  bool optionsOpen = false;

  /// The pen manager shows over the reader: every saved pen, and all the
  /// settings of the one in hand (the pen strip's Edit pens).
  bool penManagerOpen = false;

  /// The More menu, or the Customize toolbar list it leads to, is open.
  bool moreOpen = false;
  bool customizing = false;

  /// The map of places for the rail is open (a tap on its grip).
  bool placing = false;

  /// While set, a tap on the page takes the color of the ink under it and
  /// hands it here instead of drawing (the color picker's Pick from page).
  ValueChanged<Color>? onPickColor;

  /// The box drawn with Select, and the printed music copied from it.
  PageRect? selection;
  PageRect? copied;

  /// Printed music cut and not pasted is put back: leaving its pages, it
  /// can't be pasted any more.
  void takeBackCut() {
    if ((ink?.id, copied) case (final id?, final box?)) {
      ScoreMarks.takeBackCut(id, box);
    }
  }

  /// The score's ink (set by the reader) and the undo step this session
  /// started at, for Discard changes.
  ScoreInk? ink;
  int startedAt = 0;

  /// Called after each undo or redo with what it changed: the reader goes
  /// to that page if it isn't showing, and returns whether it did.
  bool Function(InkChange change)? onStep;

  /// Whether a page is on screen (set by the reader; null: they all are).
  bool Function(int page)? showsPage;

  /// Called by the page when a stylus touches or lifts (the reader uses
  /// them to return to reading after the stylus is put down).
  VoidCallback? onStylusDown;
  VoidCallback? onStylusUp;

  /// The ruler shows over the page (Ruler in More or on the rail), placed
  /// and turned as [rulerGuide] says. Strokes started near its edges run
  /// along them; others stop at it.
  bool ruler = false;
  final rulerGuide = RulerGuide();
  ShapeKind shape = ShapeKind.rectangle;

  /// How far down the screen the reader's controls reach while marking
  /// up (global logical pixels): the stamp magnifier stays below them.
  double topInset = 0;

  /// The stamp the Stamps tool places: a palette id (see `stamps.dart`).
  String stamp = 'smufl:accidentalFlat';

  /// Ink chosen with Select › Ink (indexes on [inkPage]), and ink copied
  /// from it, waiting to be pasted.
  int? inkPage;
  Set<int> inkSelection = {};
  List<InkItem>? copiedInk;

  /// The width over height of the page [copiedInk] is from (null: as the
  /// page it's pasted on).
  double? copiedAspect;

  /// While a selection is being resized: a page's ink as it would land,
  /// drawn in place of what's saved until the drag ends.
  final inkPreview = ValueNotifier<({int page, List<InkItem> items})?>(null);

  /// Ink being dragged, for the pages beside its own to show it too.
  final carried = ValueNotifier<CarriedInk?>(null);

  /// The pages being marked up, and the size ink shows at on them.
  final pageScales = PageScales();

  /// The text note open in the inline editor, if one is.
  TextEdit? textEdit;

  /// Markings' colors on the reader's paper (set by the reader).
  InkTone? tone;

  /// How far the page is lifted (logical pixels) so the note being typed
  /// stays above the on-screen keyboard.
  final keyboardLift = ValueNotifier<double>(0);

  /// Opens [edit] in the inline editor, ending any other first.
  void startText(TextEdit edit) {
    finishText();
    edit.keysBefore = FocusManager.instance.primaryFocus;
    update(() {
      textEdit = edit;
      inkSelection = {};
    });
  }

  /// Ends the note being typed (see [TextEdit.commit]); with [select] (and
  /// Settings' Select after creating on) a new note is picked up with
  /// Select, unless its layer was hidden meanwhile. Hands the keys back to
  /// what had them, for page turns.
  void finishText({bool select = true}) {
    final e = textEdit;
    if (e == null) return;
    textEdit = null;
    keyboardLift.value = 0;
    final placed = e.commit();
    final keys = e.keysBefore;
    if (keys != null && keys.context != null) keys.requestFocus();
    // The editor is still on screen this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => e.dispose());
    if (select &&
        placed != null &&
        ToolSettings.shared.selectAfterCreate &&
        e.ink.showsLayer(e.draft.layer)) {
      return selectPlaced(e.page, {placed});
    }
    notifyListeners();
  }

  /// The score's ink was read again from storage, changed by another
  /// device: on with [now], leaving what was picked up on the old. A note
  /// being typed is done, and goes on the new ink.
  void inkReplaced(ScoreInk now) {
    if (identical(now, ink)) return;
    textEdit?.moveTo(now);
    finishText(select: false);
    update(() {
      ink = now;
      startedAt = now.checkpoint();
      selection = null;
      inkPage = null;
      inkSelection = {};
    });
  }

  /// The eraser, or back from it to the pen in hand.
  void switchEraser() => choose(
    tool == AnnotationTool.eraser
        ? AnnotationTool.pencil
        : AnnotationTool.eraser,
  );

  /// The layers changed (hidden, deleted, moved; one may be every score's):
  /// ink that no longer shows isn't kept chosen, or Delete would take it
  /// unseen. A note being typed on a deleted layer goes on one that's left.
  static void layersChanged() {
    for (final s in [..._live]) {
      s.textEdit?.keepLayer();
      s.dropHiddenSelection();
    }
  }

  /// Opens the Layers popover, ending the note being typed: its layer may
  /// change there.
  void openLayers() => update(() {
    finishText(select: false);
    closePopovers();
    optionsOpen = false;
    layersOpen = true;
  });

  /// Undo, ending the note being typed first; a note changed in that edit
  /// opens again as it was. Every way to undo comes through here. Returns
  /// whether the reader moved to show the change ([onStep]).
  bool undo() {
    // Cut with Select and not pasted yet: that is what was done last.
    if (cutWaiting) {
      takeBackCut();
      update(() => copied = null);
      return false;
    }
    return _step(() => ink?.undo());
  }

  /// Select › Printed music has music cut, waiting to be pasted.
  bool get cutWaiting => switch ((ink?.id, copied)) {
    (final id?, final box?) =>
      tool == AnnotationTool.select &&
          printed &&
          ScoreMarks.of(id).cutting == box,
    _ => false,
  };

  bool redo() => _step(() => ink?.redo());

  bool _step(InkChange? Function() step) {
    final e = textEdit;
    finishText(select: false);
    final on = inkPage;
    final before = on == null ? null : this.ink?.on(on);
    final change = step();
    if (on != null && before != null) {
      keepSelection(before, this.ink?.on(on) ?? const []);
    }
    final page = e?.home;
    // The page of the note being typed is the one in use: it stays.
    if (change != null && change.page != page) {
      if (onStep?.call(change) ?? false) return true;
    }
    final was = e?.original;
    final ink = this.ink;
    if (e == null || page == null || was == null || ink == null) return false;
    final items = ink.on(page);
    final at = items.indexWhere((i) => identical(i, was));
    if (at >= 0) startText(TextEdit.open(ink, page, items[at]));
    return false;
  }

  /// The saved pen in hand: what the Pens draw with.
  NamedPreset get pen => presets[penIndex];

  /// The chosen shape's own style.
  ShapeLook get shapeLook => ToolSettings.shared.shapeLook(shape);

  /// Opens the pen manager (closing the pen strip and other popovers).
  void openPenManager() {
    closePopovers();
    update(() {
      optionsOpen = false;
      penManagerOpen = true;
    });
  }

  /// Closes the pen manager.
  void closePenManager() => update(() {
    penManagerOpen = false;
    onPickColor = null;
  });

  /// A saved pen on the rail was tapped: a new pen is picked up (and the
  /// Pens chosen); the pen in hand shows or hides its strip.
  void tapPen(int i) {
    closePopovers();
    if (tool == AnnotationTool.pencil && i == penIndex) {
      return update(() => optionsOpen = !optionsOpen);
    }
    ToolSettings.shared.set(() => ToolSettings.shared.pen = i);
    choose(AnnotationTool.pencil);
  }

  /// The rail's + (and the pen manager's New pen): a copy of the pen in
  /// hand, named New pen, goes on the end of the rack, in hand, with the
  /// pen manager open to set it up.
  void addPen() {
    closePopovers();
    // A saved, user-renamable name: kept in English.
    presets.add(pen.copy(name: 'New pen'));
    ToolSettings.shared.set(() => ToolSettings.shared.pen = presets.length - 1);
    choose(AnnotationTool.pencil);
    update(() => penManagerOpen = true);
  }

  /// A copy of the pen in hand goes right after it, and into hand.
  void duplicatePen() {
    final at = penIndex + 1;
    // A saved, user-renamable name: kept in English.
    presets.insert(at, pen.copy(name: '${pen.name} copy'));
    ToolSettings.shared.set(() => ToolSettings.shared.pen = at);
    notifyListeners();
  }

  /// The pen manager's Restore: the starting pens replace the saved ones,
  /// the first in hand. Returns the old pens and which was in hand, for
  /// undo through [replacePens].
  (List<NamedPreset>, int) restoreStartingPens() {
    final old = ([...presets], penIndex);
    replacePens(startingPresets(), 0);
    return old;
  }

  /// Puts [pens] in place of the saved pens, with pen [hand] in hand.
  void replacePens(List<NamedPreset> pens, int hand) {
    presets
      ..clear()
      ..addAll(pens);
    ToolSettings.shared.set(() => ToolSettings.shared.pen = hand);
    notifyListeners();
  }

  /// Moves saved pen [from] to [to] (an index in the list without it),
  /// keeping the same pen in hand.
  void movePen(int from, int to) {
    if (from == to || from < 0 || from >= presets.length) return;
    final hand = pen;
    presets.insert(to.clamp(0, presets.length - 1), presets.removeAt(from));
    ToolSettings.shared.set(
      () => ToolSettings.shared.pen = presets.indexOf(hand),
    );
    notifyListeners();
  }

  /// Picks up the pen [stroke] was drawn with: the saved pen of its look,
  /// or, with none, a new one of its look (named New pen) with the pen
  /// manager open, as the rail's + adds one.
  void takePen(InkItem stroke) {
    closePopovers();
    final flat = stroke.kind == InkKind.highlighter;
    final at = presets.indexWhere(
      (p) =>
          p.flat == flat &&
          p.color.toARGB32() == stroke.shownColor.toARGB32() &&
          (p.width - stroke.width).abs() < 0.01 &&
          (p.opacity - stroke.opacity).abs() < 0.01,
    );
    if (at >= 0) {
      ToolSettings.shared.set(() => ToolSettings.shared.pen = at);
      return choose(AnnotationTool.pencil);
    }
    presets.add(
      NamedPreset(
        // A saved, user-renamable name: kept in English.
        'New pen',
        stroke.shownColor,
        stroke.width,
        stroke.opacity,
        end: flat ? PenEnd.flat : PenEnd.round,
      ),
    );
    ToolSettings.shared.set(() => ToolSettings.shared.pen = presets.length - 1);
    choose(AnnotationTool.pencil);
    update(() => penManagerOpen = true);
  }

  /// Takes up the Stamps tool with stamp [id] chosen, ready to place.
  void takeStamp(String id) {
    closePopovers();
    choose(AnnotationTool.stamps);
    update(() {
      stamp = id;
      optionsOpen = false;
    });
  }

  /// Saved pens, shared by every reader. Never empty while drawing.
  static final presets = startingPresets();

  /// Which saved pen is in hand, kept in range of [presets].
  static int get penIndex => ToolSettings.shared.pen.clamp(
    0,
    presets.isEmpty ? 0 : presets.length - 1,
  );

  /// Removes saved pen [i] (never the last), keeping the same pen in hand
  /// when another goes; returns it, for undo.
  static NamedPreset? removePen(int i) {
    if (presets.length <= 1 || i < 0 || i >= presets.length) return null;
    final t = ToolSettings.shared;
    final hand = penIndex;
    final gone = presets.removeAt(i);
    t.set(() => t.pen = hand > i ? hand - 1 : penIndex);
    return gone;
  }

  /// Puts [p] back at [i] (undoing [removePen]).
  static void restorePen(int i, NamedPreset p) {
    if (presets.contains(p)) return;
    final t = ToolSettings.shared;
    final hand = penIndex;
    final at = i.clamp(0, presets.length);
    presets.insert(at, p);
    t.set(() => t.pen = hand >= at ? hand + 1 : hand);
  }

  /// Markup starts: the first pen on the rack goes in hand.
  static void takeFirstPen() {
    if (penIndex == 0) return;
    ToolSettings.shared.set(() => ToolSettings.shared.pen = 0);
  }

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  @override
  void notifyListeners() {
    final now = (tool, pen);
    if (now != _hand) {
      before = _hand;
      _hand = now;
    }
    super.notifyListeners();
  }

  void choose(AnnotationTool t) => update(() {
    finishText(select: false);
    onPickColor = null;
    // Select is picked from its options, so those show straight away;
    // Stamps' and Shapes' pickers do too, as Settings › Annotation says.
    final settings = ToolSettings.shared;
    optionsOpen = switch (t) {
      AnnotationTool.select => true,
      AnnotationTool.stamps => settings.stampsOpenPicker,
      AnnotationTool.shapes => settings.shapesOpenPicker,
      _ => false,
    };
    tool = t;
    if (t != AnnotationTool.select) {
      selection = null;
      inkSelection = {};
    }
  });

  /// A tool on the rail was tapped: a new tool is chosen; the chosen one
  /// shows or hides its options. Either way other popovers close.
  void tapTool(AnnotationTool t) {
    closePopovers();
    if (t != tool) return choose(t);
    update(() => optionsOpen = !optionsOpen);
  }

  /// Closes the More menu, Customize toolbar, the rail's places, Layers
  /// and Pick from page.
  void closePopovers() {
    moreOpen = false;
    customizing = false;
    placing = false;
    layersOpen = false;
    onPickColor = null;
  }
}
