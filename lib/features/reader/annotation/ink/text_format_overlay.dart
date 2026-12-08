import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../rail/text_format_tools.dart';

/// The format bar of the note being typed, over the whole screen: just
/// above the note ([note], in this overlay's pixels), or below it when
/// there's no room above. Its popovers open beyond the bar, away from the
/// note, or on the note's other side when there's no room there. All of
/// it stays clear of the screen's edges, the reader's controls and the
/// on-screen keyboard, at its usual size at any zoom.
class TextFormatOverlay extends StatelessWidget {
  const TextFormatOverlay({
    required this.session,
    required this.note,
    super.key,
  });

  final AnnotationSession session;
  final ValueListenable<Rect?> note;

  @override
  Widget build(BuildContext context) {
    final m = MediaQuery.of(context);
    return ValueListenableBuilder<Rect?>(
      valueListenable: note,
      builder: (context, rect, _) {
        if (rect == null) return const SizedBox.shrink();
        return TextFormatTools(
          session: session,
          onDone: session.finishText,
          layout: (bar, popover, at) => CustomMultiChildLayout(
            delegate: _Layout(
              note: rect,
              padding: EdgeInsets.fromLTRB(
                m.padding.left,
                math.max(m.padding.top, session.topInset),
                m.padding.right,
                math.max(m.padding.bottom, m.viewInsets.bottom),
              ),
              popoverAt: at,
            ),
            children: [
              LayoutId(
                id: _Part.bar,
                child: FrostedPanel(
                  radius: 14,
                  padding: const EdgeInsets.all(5),
                  child: bar,
                ),
              ),
              if (popover != null)
                LayoutId(
                  id: _Part.popover,
                  child: FrostedPanel(
                    radius: 14,
                    padding: const EdgeInsets.all(12),
                    child: popover,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

enum _Part { bar, popover }

class _Layout extends MultiChildLayoutDelegate {
  _Layout({required this.note, required this.padding, required this.popoverAt});

  final Rect note;
  final EdgeInsets padding;
  final double popoverAt;

  static const gap = 10.0;
  static const margin = 8.0;

  @override
  void performLayout(Size size) {
    final safe = padding.deflateRect(Offset.zero & size).deflate(margin);
    final loose = BoxConstraints.loose(
      Size(math.max(0, safe.width), math.max(0, safe.height)),
    );
    double fit(double v, double lo, double hi) => v.clamp(lo, math.max(lo, hi));

    final bar = layoutChild(_Part.bar, loose);
    final above = note.top - gap - bar.height >= safe.top;
    final barTop = fit(
      above ? note.top - gap - bar.height : note.bottom + gap,
      safe.top,
      safe.bottom - bar.height,
    );
    final barLeft = fit(note.left, safe.left, safe.right - bar.width);
    positionChild(_Part.bar, Offset(barLeft, barTop));

    if (!hasChild(_Part.popover)) return;
    final pop = layoutChild(_Part.popover, loose);
    final beyond = above
        ? barTop - gap - pop.height
        : barTop + bar.height + gap;
    final fits = above
        ? beyond >= safe.top
        : beyond + pop.height <= safe.bottom;
    final other = above ? note.bottom + gap : note.top - gap - pop.height;
    positionChild(
      _Part.popover,
      Offset(
        fit(barLeft + popoverAt, safe.left, safe.right - pop.width),
        fit(fits ? beyond : other, safe.top, safe.bottom - pop.height),
      ),
    );
  }

  @override
  bool shouldRelayout(_Layout old) =>
      old.note != note || old.padding != padding || old.popoverAt != popoverAt;
}
