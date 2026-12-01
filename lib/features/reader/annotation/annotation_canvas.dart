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

/// Laid over page [page] while annotating, for the tools that act on the
/// page itself:
/// - Link: tap the sign to start a jump, then (on any page) tap where it
///   lands; the link is added to [marks]. Drag a link's sign to move it.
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

  /// Short confirmations ("Link added").
  final ValueChanged<String>? onMessage;

  @override
  State<AnnotationCanvas> createState() => _AnnotationCanvasState();
}

class _AnnotationCanvasState extends State<AnnotationCanvas> {
  Offset? _dragStart;

  AnnotationSession get _s => widget.session;
  bool get _printed => _s.tool == AnnotationTool.select && _s.printed;

  Offset _frac(Offset local, Size size) => Offset(
    (local.dx / size.width).clamp(0.0, 1.0),
    (local.dy / size.height).clamp(0.0, 1.0),
  );

  void _tap(Offset at) {
    if (_s.tool == AnnotationTool.link) {
      final start = _s.linkStart;
      if (start == null) {
        _s.update(() => _s.linkStart = (page: widget.page, at: at));
        return;
      }
      widget.marks.links.add(
        JumpLink(
          label: context.l10n.annotationLinkDefaultLabel,
          from: start.page,
          at: start.at,
          to: widget.page,
          landing: at,
        ),
      );
      widget.marks.changed();
      _s.update(() => _s.linkStart = null);
      widget.onMessage?.call(
        context.l10n.annotationLinkAdded(start.page + 1, widget.page + 1),
      );
    } else if (_printed && _s.copied != null) {
      final c = _s.copied!;
      widget.marks.pastes.add(
        PastedMusic(from: c.page, rect: c.rect, page: widget.page, at: at),
      );
      widget.marks.changed();
      _s.update(() => _s.copied = null);
      widget.onMessage?.call(context.l10n.annotationPastedMusic(c.page + 1));
    }
  }

  /// Link tool: the link whose sign is being dragged.
  JumpLink? _movingLink;

  /// Link tool: pressing on a link's sign on this page and dragging moves
  /// the sign.
  void _linkDragStart(Offset local, Size size) {
    for (final l in widget.marks.links.reversed) {
      if (l.from != widget.page) continue;
      final sign = Offset(l.at.dx * size.width, l.at.dy * size.height);
      if ((sign - local).distance < 32) {
        _movingLink = l;
        return;
      }
    }
  }

  void _linkDragUpdate(Offset local, Size size) {
    final l = _movingLink;
    if (l == null) return;
    l.at = Offset(
      (local.dx / size.width).clamp(0.02, 0.98),
      (local.dy / size.height).clamp(0.02, 0.98),
    );
    widget.marks.changed();
  }

  void _copy({required bool cut}) {
    final sel = _s.selection!;
    if (cut) {
      widget.marks.cuts.add(sel);
      widget.marks.changed();
    }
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
        final active = _s.tool == AnnotationTool.link || _printed;
        if (!active) {
          return InkCanvas(session: _s, ink: widget.ink, page: widget.page);
        }
        return LayoutBuilder(
          builder: (context, box) {
            final l10n = context.l10n;
            final size = box.biggest;
            final sel = _s.selection;
            final start = _s.linkStart;
            final linking = _s.tool == AnnotationTool.link;
            final boxing = _printed && _s.copied == null;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => _tap(_frac(d.localPosition, size)),
              onPanStart: linking
                  ? (d) => _linkDragStart(d.localPosition, size)
                  : boxing
                  ? (d) => _dragStart = _frac(d.localPosition, size)
                  : null,
              onPanUpdate: linking
                  ? (d) => _linkDragUpdate(d.localPosition, size)
                  : boxing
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
              onPanEnd: linking ? (_) => _movingLink = null : null,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (start != null && start.page == widget.page)
                    Positioned(
                      left: start.at.dx * size.width - 14,
                      top: start.at.dy * size.height - 14,
                      child: const IgnorePointer(
                        child: AppIcon(
                          TablerIcons.link,
                          size: 24,
                          color: EncoreColors.amber,
                        ),
                      ),
                    ),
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
                    Positioned(
                      left: sel.rect.left * size.width,
                      top: (sel.rect.bottom * size.height + 8).clamp(
                        0,
                        size.height - 48,
                      ),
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
                              onTap: () => _s.update(() => _s.selection = null),
                            ),
                          ],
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
