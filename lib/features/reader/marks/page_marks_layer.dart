import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../pages_shown.dart';
import 'action_buttons_editor.dart';
import 'button_wait.dart';
import 'link_look.dart';
import 'link_marker.dart';
import 'mark_chip.dart';
import 'score_marks.dart';
import 'split_line.dart';
import 'split_menu.dart';
import 'wait_disc.dart';

/// A mark that flashes for a moment ([PageMarksLayer.flash]): a link's
/// landing after a jump, or a button a pedal ran. [tick] counts flashes.
typedef MarkFlash = ({Object? mark, int tick});

/// Marks drawn over one page, in page fractions so they follow the page at
/// any size: each link's numbered circles (its start, tap to jump with
/// [onJump]; and its fainter landing), on-page buttons (tap to run,
/// [onButton]) and, with [halfPage], the half-page split line. Circles keep
/// their size on screen whatever the [zoom].
///
/// With an [editor] (the Buttons editor is open), tapping a mark
/// selects it and dragging moves it (a link's start or landing). Without
/// one, holding a mark asks to edit it ([onHold]).
class PageMarksLayer extends StatelessWidget {
  const PageMarksLayer({
    required this.marks,
    required this.page,
    required this.halfPage,
    required this.onJump,
    required this.onButton,
    this.zoom,
    this.night = false,
    this.editor,
    this.onHold,
    this.flash = (mark: null, tick: 0),
    this.chrome,
    this.splitShown,
    this.pageCount = 1,
    this.lines,
    this.onSplitsOff,
    this.waiting,
    super.key,
  });

  /// Ticks when the reader's bars show or hide; with [splitShown] (the
  /// bars are up), the split line shows only with them.
  final Listenable? chrome;
  final ValueGetter<bool>? splitShown;

  /// The score's length, for the split menu's Use on every page.
  final int pageCount;

  /// This page's lines of music, for snapping the split into a gap.
  final PageLineSpans? Function()? lines;

  /// Turns Stop at splits off for the score, from the split menu.
  final VoidCallback? onSplitsOff;

  /// The button waiting to act, if any: it shows its countdown.
  final ButtonCountdown? waiting;

  final ScoreMarks marks;

  /// 0-based page.
  final int page;
  final bool halfPage;
  final ValueChanged<JumpLink> onJump;
  final ValueChanged<PageButton> onButton;
  final ValueListenable<Matrix4>? zoom;
  final bool night;
  final ActionButtonsEditor? editor;
  final ValueChanged<Object>? onHold;
  final MarkFlash flash;

  @override
  Widget build(BuildContext context) {
    final look = LinkLook.shared;
    final layer = ListenableBuilder(
      // Not the zoom: a pinch or pan would build every mark again each frame.
      // Only the circles follow it, keeping their size ([_CounterScale]).
      listenable: Listenable.merge([marks, look, ?editor, ?chrome, ?waiting]),
      builder: (context, _) => LayoutBuilder(
        builder: (context, box) {
          final size = box.biggest;
          final k = (size.width / 600).clamp(0.6, 1.6);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              if (halfPage) _split(k),
              for (final (i, l) in marks.links.indexed) ...[
                if (l.to == page || _held(l, landing: true))
                  _link(size, l, i, look, landing: true),
                if (l.from == page || _held(l)) _link(size, l, i, look),
              ],
              for (final b in marks.buttons)
                if ((b.page == page || _held(b)) &&
                    !identical(b, editor?.converting))
                  editor == null && identical(waiting?.button, b)
                      ? _countdown(size, b)
                      : _button(context, size, b, k),
              // The empty spot the editor's menu is asking about.
              if (editor?.spot case final s? when s.page == page)
                _at(size, s.at, const IgnorePointer(child: _SpotRing())),
            ],
          );
        },
      ),
    );
    return _DragOnPage(
      editor: editor,
      page: page,
      child: ShownPageArea(pages: editor?.drag.pages, page: page, child: layer),
    );
  }

  /// [mark] was picked up on this page and is still held, wherever it has
  /// been dragged to.
  bool _held(Object mark, {bool landing = false}) =>
      editor?.drag.holds(mark, page, landing: landing) ?? false;

  /// [child] is unseen while it's only held here, dragged to page [on].
  Widget _unlessAway(int on, Widget child) =>
      Opacity(opacity: on == page ? 1 : 0, child: child);

  /// The split line, fading in and out with the reader's bars.
  Widget _split(double k) {
    final shown = splitShown?.call() ?? true;
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: !shown,
        child: AnimatedOpacity(
          opacity: shown ? 1 : 0,
          duration: const Duration(milliseconds: 200),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              SplitLine(
                marks: marks,
                page: page,
                scale: k,
                pageCount: pageCount,
                lines: lines,
                onTurnOff: onSplitsOff,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _at(Size size, Offset at, Widget child) => Positioned(
    left: at.dx * size.width,
    top: at.dy * size.height,
    child: FractionalTranslation(
      translation: const Offset(-0.5, -0.5),
      child: child,
    ),
  );

  Widget _link(
    Size size,
    JumpLink l,
    int i,
    LinkLook look, {
    bool landing = false,
  }) {
    final e = editor;
    final at = landing ? l.landing : l.at;
    void move(Offset finger) {
      // Undo put another in its place.
      if (!_held(l, landing: landing)) return;
      final to = e?.drag.moved(landing ? l.to : l.from, finger);
      if (to == null) return;
      if (landing) {
        l
          ..to = to.page
          ..landing = to.at;
      } else {
        l
          ..from = to.page
          ..at = to.at;
      }
      marks.moving();
    }

    final marker = _CounterScale(
      zoom: zoom,
      child: LinkMarker(
        color: l.color,
        number: i + 1,
        radius: l.size ?? look.size,
        look: look,
        landing: landing,
        night: night,
        selected: e != null && identical(e.selectedLink, l),
        dashed: e != null,
        flash: landing && identical(flash.mark, l) ? flash.tick : 0,
        onTap: e != null
            ? () => e.selectLink(l)
            : landing
            ? null
            : () => onJump(l),
        onLongPress: e == null && !landing && onHold != null
            ? () => onHold!(l)
            : null,
        onDragStart: e == null
            ? null
            : (finger) {
                e.record();
                e.drag.start(l, page, at, finger, landing: landing);
              },
        onDrag: e == null ? null : move,
        onDragEnd: e == null
            ? null
            : () {
                e.drag.end();
                e.changed();
              },
      ),
    );
    // A landing isn't something to tap while reading.
    return _at(
      size,
      at,
      e != null
          ? _unlessAway(landing ? l.to : l.from, marker)
          : landing
          ? IgnorePointer(child: marker)
          : marker,
    );
  }

  /// [b] while it waits: its countdown, the same size on screen at any zoom
  /// and kept whole on the page when the button sits at its edge.
  Widget _countdown(Size size, PageButton b) => ListenableBuilder(
    listenable: Listenable.merge([zoom]),
    builder: (context, _) {
      final d = WaitDisc.sizeFor(b.size);
      final scale = _scaleOf(zoom);
      final r = d / scale / 2;
      double inside(double at, double span) =>
          (at * span).clamp(r, math.max(r, span - r));
      return Positioned(
        left: inside(b.at.dx, size.width) - d / 2,
        top: inside(b.at.dy, size.height) - d / 2,
        child: Transform.scale(
          scale: 1 / scale,
          child: WaitDisc(
            key: ObjectKey(b),
            waiting: waiting!,
            button: b,
            onTap: () => onButton(b),
            onLongPress: onHold == null ? null : () => onHold!(b),
          ),
        ),
      );
    },
  );

  Widget _button(BuildContext context, Size size, PageButton b, double k) {
    final e = editor;
    final chip = MarkChip(
      // The reader finds the button on screen by it, to open its note there.
      key: ObjectKey(b),
      icon: b.action.icon,
      label: b.label.isEmpty ? b.action.label(context.l10n) : b.label,
      color: b.color,
      scale: k * b.size.scale,
      selected: e != null && identical(b, e.selectedButton),
      dashed: e != null,
      flash: identical(flash.mark, b) ? flash.tick : 0,
      onTap: () => e != null ? e.selectButton(b) : onButton(b),
      onLongPress: e == null && onHold != null ? () => onHold!(b) : null,
    );
    if (e == null) return _at(size, b.at, chip);
    return _at(
      size,
      b.at,
      GestureDetector(
        onPanStart: (d) {
          e.record();
          e.drag.start(b, page, b.at, d.globalPosition);
        },
        onPanUpdate: (d) {
          if (!_held(b)) return;
          final to = e.drag.moved(b.page, d.globalPosition);
          if (to == null) return;
          b
            ..page = to.page
            ..at = to.at;
          marks.moving();
        },
        onPanEnd: (_) {
          e.drag.end();
          e.changed();
        },
        child: _unlessAway(b.page, chip),
      ),
    );
  }
}

/// Ends a drag begun on [page] when the page goes from under it (turned by
/// a pedal or Autoturn): its gesture never says so. The mark stays where it
/// got to, and is saved.
class _DragOnPage extends StatefulWidget {
  const _DragOnPage({
    required this.editor,
    required this.page,
    required this.child,
  });

  final ActionButtonsEditor? editor;
  final int page;
  final Widget child;

  @override
  State<_DragOnPage> createState() => _DragOnPageState();
}

class _DragOnPageState extends State<_DragOnPage> {
  @override
  void didUpdateWidget(_DragOnPage old) {
    super.didUpdateWidget(old);
    if (old.page != widget.page || !identical(old.editor, widget.editor)) {
      _leave(old);
    }
  }

  @override
  void dispose() {
    _leave(widget);
    super.dispose();
  }

  void _leave(_DragOnPage w) {
    final e = w.editor;
    if (e == null || !e.drag.endOn(w.page)) return;
    // Not while building. Only the marks: the editor may have gone too.
    WidgetsBinding.instance.addPostFrameCallback((_) => e.marks.changed());
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The ring on the spot the editor's menu is asking about.
class _SpotRing extends StatelessWidget {
  const _SpotRing();

  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: EncoreColors.amber.withValues(alpha: 0.25),
      border: Border.all(color: EncoreColors.amber, width: 2.5),
    ),
  );
}

double _scaleOf(ValueListenable<Matrix4>? zoom) =>
    zoom?.value.getMaxScaleOnAxis() ?? 1;

/// [child] shrunk by the [zoom]'s scale, so it keeps its size on screen.
/// Builds again only when the scale changes, not as a zoomed page pans.
class _CounterScale extends StatefulWidget {
  const _CounterScale({required this.zoom, required this.child});

  final ValueListenable<Matrix4>? zoom;
  final Widget child;

  @override
  State<_CounterScale> createState() => _CounterScaleState();
}

class _CounterScaleState extends State<_CounterScale> {
  late double _scale = _scaleOf(widget.zoom);

  @override
  void initState() {
    super.initState();
    widget.zoom?.addListener(_zoomed);
  }

  @override
  void didUpdateWidget(_CounterScale old) {
    super.didUpdateWidget(old);
    if (identical(old.zoom, widget.zoom)) return;
    old.zoom?.removeListener(_zoomed);
    widget.zoom?.addListener(_zoomed);
    _scale = _scaleOf(widget.zoom);
  }

  @override
  void dispose() {
    widget.zoom?.removeListener(_zoomed);
    super.dispose();
  }

  void _zoomed() {
    final scale = _scaleOf(widget.zoom);
    if ((scale - _scale).abs() > 1e-4) setState(() => _scale = scale);
  }

  @override
  Widget build(BuildContext context) =>
      Transform.scale(scale: 1 / _scale, child: widget.child);
}
