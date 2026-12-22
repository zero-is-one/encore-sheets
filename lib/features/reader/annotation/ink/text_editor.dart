import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/unsaved_work.dart';
import '../annotation_session.dart';
import 'ink_model.dart';
import 'ink_paint_parts.dart';
import 'ink_text_metrics.dart';
import 'text_drag.dart';
import 'text_edit.dart';
import 'text_format_overlay.dart';

/// The note being typed, edited where it sits on a page of [size]: its
/// fill and border drawn as on the page, its text in an editor in the
/// note's own face, size, color, alignment and line spacing, scaled with
/// the page, so it reads as it will once done. A thin outline marks it, and
/// it can be dragged to another place (see [TextDragArea]). Its format
/// bar floats just
/// above it (see [TextFormatOverlay]); Done there, Escape, a tap elsewhere
/// or the app going to the background end it. It keeps itself above the
/// on-screen keyboard by lifting the page.
class TextEditor extends StatefulWidget {
  const TextEditor({
    required this.session,
    required this.edit,
    required this.size,
    super.key,
  });

  final AnnotationSession session;
  final TextEdit edit;
  final Size size;

  /// Room for the caret past the end of a line (its width and gap), which
  /// the editor keeps clear of the text, plus a pixel of slack so rounding
  /// never wraps the last letter.
  static const caretRoom = 4.0;

  /// How far outside its box a press still holds the note, to drag it.
  static const edge = 12.0;

  /// [edit]'s box on a page of [size], in pixels.
  static Rect boxOn(TextEdit edit, Size size) {
    final d = edit.draft;
    final b = d.boundsOn(size.width / size.height);
    return Rect.fromLTRB(
      b.left * size.width,
      b.top * size.height,
      b.right * size.width,
      b.bottom * size.height,
    );
  }

  @override
  State<TextEditor> createState() => _TextEditorState();
}

class _TextEditorState extends State<TextEditor> {
  late final AppLifecycleListener _life;
  final _bar = OverlayPortalController();

  /// The note's box on screen, in the overlay's pixels, for its bar.
  final _note = ValueNotifier<Rect?>(null);

  @override
  void initState() {
    super.initState();
    widget.edit.addListener(_changed);
    // Away from the app: what's typed so far is kept.
    _life = AppLifecycleListener(
      onHide: () => widget.session.finishText(),
      onPause: () => widget.session.finishText(),
    );
    UnsavedWork.savers.add(_keep);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.edit.focus.requestFocus();
    });
    _bar.show();
    _follow();
  }

  /// The app is closing, or a link takes the page away.
  Future<bool>? _keep() {
    widget.session.finishText();
    return null;
  }

  /// After every frame (but asking for none) the bar's anchor follows the
  /// note, as it's typed, zoomed, scrolled or lifted.
  void _follow() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    _note.value = _measure();
    _follow();
  });

  Rect? _measure() {
    final box = context.findRenderObject() as RenderBox?;
    final overlay = Overlay.maybeOf(context)?.context.findRenderObject();
    if (box == null || !box.attached || !box.hasSize) return null;
    if (overlay is! RenderBox || !overlay.attached) return null;
    final r = TextEditor.boxOn(widget.edit, widget.size);
    return Rect.fromPoints(
      overlay.globalToLocal(box.localToGlobal(r.topLeft)),
      overlay.globalToLocal(box.localToGlobal(r.bottomRight)),
    );
  }

  @override
  void didUpdateWidget(TextEditor old) {
    super.didUpdateWidget(old);
    if (old.edit != widget.edit) {
      old.edit.removeListener(_changed);
      widget.edit.addListener(_changed);
    }
  }

  @override
  void dispose() {
    UnsavedWork.savers.remove(_keep);
    widget.edit.removeListener(_changed);
    _life.dispose();
    _note.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  /// The note is being dragged: the page keeps still under it.
  bool _dragging = false;

  /// Moves the note by [by] pixels, its middle staying on the page.
  void _drag(Offset by) {
    final size = widget.size;
    final c = TextEditor.boxOn(widget.edit, size).center;
    final to = Offset(
      (c.dx + by.dx).clamp(0, size.width),
      (c.dy + by.dy).clamp(0, size.height),
    );
    widget.edit.moveBy(
      Offset((to.dx - c.dx) / size.width, (to.dy - c.dy) / size.height),
    );
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.escape) {
      widget.session.finishText();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Lifts the page just enough that the box clears the on-screen
  /// keyboard; back down once the keyboard has gone.
  void _clearKeyboard(double keyboard) {
    if (_dragging) return;
    final lift = widget.session.keyboardLift;
    if (keyboard <= 0) {
      lift.value = 0;
      return;
    }
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final r = TextEditor.boxOn(widget.edit, widget.size);
    final bottom = box.localToGlobal(r.bottomLeft).dy + 12;
    final screen = MediaQuery.sizeOf(context).height;
    final over = bottom - (screen - keyboard);
    if (over.abs() < 1) return;
    lift.value = math.max(0, lift.value + over);
  }

  @override
  Widget build(BuildContext context) {
    final edit = widget.edit;
    final d = edit.draft;
    final size = widget.size;
    final k = size.width / 800;
    final tone = widget.session.tone;
    final color = d.color.withValues(alpha: d.color.a * d.opacity);
    final shown = tone == null ? color : tone(color);
    final l = layoutInkText(d.text, d.width, shown, d.style, k);
    final inner = l.box.width - l.textAt.dx * 2;
    // Exactly the note's style: the field would otherwise merge in the
    // theme's, whose letter spacing widens the text past the measured box
    // and wraps the last letter onto a line of its own.
    final style = l.painter.text!.style!.copyWith(
      inherit: false,
      textBaseline: TextBaseline.alphabetic,
    );
    final box = TextEditor.boxOn(edit, size);
    final field = Rect.fromLTWH(
      box.left + l.textAt.dx,
      box.top + l.textAt.dy,
      inner + TextEditor.caretRoom,
      l.painter.height,
    );
    l.dispose();
    final hold = box.inflate(TextEditor.edge);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _clearKeyboard(keyboard);
    });
    final editor = Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(painter: _FramePainter(d, k, tone)),
          ),
        ),
        Positioned.fromRect(
          rect: hold,
          child: MouseRegion(
            cursor: SystemMouseCursors.move,
            child: Padding(
              padding: const EdgeInsets.all(TextEditor.edge - 4),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: EncoreColors.amber.withValues(alpha: 0.7),
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: field.left,
          top: field.top,
          width: field.width,
          child: Focus(
            onKeyEvent: _key,
            child: Material(
              type: MaterialType.transparency,
              // Unscaled, as the note is measured and drawn on the page.
              child: MediaQuery.withNoTextScaling(
                child: TextField(
                  controller: edit.controller,
                  focusNode: edit.focus,
                  style: style,
                  textAlign: d.style.align.textAlign,
                  textDirection: inkTextDirection(d.text),
                  maxLines: null,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  cursorColor: EncoreColors.amber,
                  cursorWidth: 2,
                  scrollPadding: EdgeInsets.zero,
                  decoration: const InputDecoration.collapsed(hintText: null),
                  // Taps on the format bar keep the note open; a tap
                  // elsewhere on the page ends it (see the canvas).
                  onTapOutside: (_) {},
                ),
              ),
            ),
          ),
        ),
        Positioned.fromRect(
          rect: hold,
          child: TextDragArea(
            field: field.shift(-hold.topLeft),
            onStart: () => _dragging = true,
            onMove: _drag,
            onEnd: () => setState(() => _dragging = false),
          ),
        ),
      ],
    );
    return OverlayPortal(
      controller: _bar,
      overlayChildBuilder: (context) => Positioned.fill(
        child: TextFormatOverlay(session: widget.session, note: _note),
      ),
      child: editor,
    );
  }
}

/// The note's fill and border, without its letters (the editor shows
/// those).
class _FramePainter extends CustomPainter {
  _FramePainter(this.item, this.k, this.tone);

  final InkItem item;
  final double k;
  final InkTone? tone;

  @override
  void paint(Canvas canvas, Size size) {
    if (item.points.isEmpty) return;
    final p = item.points.first;
    final c = item.color.withValues(alpha: item.color.a * item.opacity);
    paintText(
      canvas,
      Offset(p.dx * size.width, p.dy * size.height),
      item,
      c,
      k,
      tone: tone,
      glyphs: false,
    );
  }

  @override
  bool shouldRepaint(_FramePainter old) =>
      old.item != item || old.k != k || old.tone != tone;
}
