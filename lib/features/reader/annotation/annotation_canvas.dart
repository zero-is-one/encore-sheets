import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../annotation/toolbar_parts.dart';
import '../marks/score_marks.dart';
import 'annotation_session.dart';
import 'ink/ink_canvas.dart';
import 'ink/ink_model.dart';
import 'printed_paste.dart';

/// Laid over page [page] while annotating, for the tools that act on the
/// page itself:
/// - Select › Printed music: draw a box, then Copy or Cut it; with music
///   copied, tap anywhere to paste it there
/// Every other tool draws ink ([InkCanvas]).
class AnnotationCanvas extends StatefulWidget {
  const AnnotationCanvas({
    required this.session,
    required this.ink,
    required this.marks,
    required this.page,
    this.onMessage,
    super.key,
  });

  final AnnotationSession session;
  final ScoreInk ink;
  final ScoreMarks marks;
  final int page;

  /// Short confirmations ("Pasted").
  final ValueChanged<String>? onMessage;

  @override
  State<AnnotationCanvas> createState() => _AnnotationCanvasState();
}

class _AnnotationCanvasState extends State<AnnotationCanvas> {
  Offset? _dragStart;

  AnnotationSession get _s => widget.session;

  @override
  void initState() {
    super.initState();
    _s.pageScales.add(context, widget.page);
  }

  @override
  void didUpdateWidget(AnnotationCanvas old) {
    super.didUpdateWidget(old);
    if (old.session != _s) old.session.pageScales.remove(context);
    _s.pageScales.add(context, widget.page);
  }

  @override
  void dispose() {
    _s.pageScales.remove(context);
    // Marking up ends, or the page goes: a note typed on it is done.
    final s = _s;
    final e = s.textEdit;
    if (e != null && e.page == widget.page) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (identical(s.textEdit, e)) s.finishText();
      });
    }
    super.dispose();
  }

  bool get _printed => _s.tool == AnnotationTool.select && _s.printed;

  Offset _frac(Offset local, Size size) => Offset(
    (local.dx / size.width).clamp(0.0, 1.0),
    (local.dy / size.height).clamp(0.0, 1.0),
  );

  void _tap(Offset at) {
    if (_printed && _s.copied != null) {
      final c = _s.copied!;
      pasteWithUndo(
        widget.ink,
        widget.marks,
        PastedMusic(from: c.page, rect: c.rect, page: widget.page, at: at),
      );
      _s.update(() => _s.copied = null);
      widget.onMessage?.call(context.l10n.annotationPastedMusic(c.page + 1));
    }
  }

  void _copy({required bool cut}) {
    final sel = _s.selection!;
    if (cut) widget.marks.cutPrinted(sel);
    _s.update(() {
      _s.copied = sel;
      _s.selection = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _s,
      builder: (context, _) {
        if (!_printed) {
          return InkCanvas(session: _s, ink: widget.ink, page: widget.page);
        }
        return LayoutBuilder(
          builder: (context, box) {
            final l10n = context.l10n;
            final size = box.biggest;
            final sel = _s.selection;
            final boxing = _s.copied == null;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => _tap(_frac(d.localPosition, size)),
              onPanStart: boxing
                  ? (d) => _dragStart = _frac(d.localPosition, size)
                  : null,
              onPanUpdate: boxing
                  ? (d) => _s.update(
                      () => _s.selection = (
                        page: widget.page,
                        rect: Rect.fromPoints(
                          _dragStart!,
                          _frac(d.localPosition, size),
                        ),
                      ),
                    )
                  : null,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (sel != null && sel.page == widget.page) ...[
                    Positioned.fromRect(
                      rect: Rect.fromLTWH(
                        sel.rect.left * size.width,
                        sel.rect.top * size.height,
                        sel.rect.width * size.width,
                        sel.rect.height * size.height,
                      ),
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: EncoreColors.amber.withValues(alpha: 0.12),
                            border: Border.all(
                              color: EncoreColors.amber,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: CustomSingleChildLayout(
                        delegate: _UnderBox(
                          Offset(
                            sel.rect.left * size.width,
                            sel.rect.bottom * size.height + 8,
                          ),
                        ),
                        // Smaller on a page too narrow for it.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: FrostedPanel(
                            padding: const EdgeInsets.all(4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ToolbarPill(
                                  label: l10n.annotationSelectionCopy,
                                  onTap: () => _copy(cut: false),
                                ),
                                const SizedBox(width: 4),
                                ToolbarPill(
                                  label: l10n.annotationSelectionCut,
                                  onTap: () => _copy(cut: true),
                                ),
                                const SizedBox(width: 4),
                                ToolbarButton(
                                  icon: TablerIcons.x,
                                  tooltip: l10n.commonCancel,
                                  onTap: () =>
                                      _s.update(() => _s.selection = null),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// Puts the bar with its corner at [at], or as near as keeps it on the page:
/// outside it, it takes no touches.
class _UnderBox extends SingleChildLayoutDelegate {
  const _UnderBox(this.at);

  final Offset at;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) => Offset(
    at.dx.clamp(0, math.max(0, size.width - childSize.width)),
    at.dy.clamp(0, math.max(0, size.height - childSize.height)),
  );

  @override
  bool shouldRelayout(_UnderBox old) => old.at != at;
}
