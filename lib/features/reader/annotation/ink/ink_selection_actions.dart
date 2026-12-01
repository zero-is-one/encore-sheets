import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../annotation_session.dart';
import '../toolbar_parts.dart';

/// Copy, Cut, Delete and recolour for ink chosen with Select › Ink.
class InkSelectionActions extends StatelessWidget {
  const InkSelectionActions({required this.session, super.key});

  final AnnotationSession session;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final ink = s.ink;
    final page = s.inkPage;
    if (ink == null || page == null) return const SizedBox.shrink();
    final items = ink.on(page);
    final chosen = [
      for (final n in s.inkSelection)
        if (n < items.length) items[n],
    ];

    void remove() {
      ink.setPage(page, [
        for (final (n, i) in items.indexed)
          if (!s.inkSelection.contains(n)) i,
      ]);
      s.update(() => s.inkSelection = {});
    }

    final l10n = context.l10n;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        ToolbarPill(
          label: l10n.annotationSelectionCopy,
          onTap: () => s.update(() {
            s.copiedInk = chosen;
            s.inkSelection = {};
          }),
        ),
        ToolbarPill(
          label: l10n.annotationSelectionCut,
          onTap: () {
            s.update(() => s.copiedInk = chosen);
            remove();
          },
        ),
        ToolbarPill(label: l10n.commonDelete, onTap: remove),
        for (final c in quickColors)
          GestureDetector(
            onTap: () => ink.setPage(page, [
              for (final (n, i) in items.indexed)
                s.inkSelection.contains(n) ? i.recoloured(c) : i,
            ]),
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: c,
                shape: BoxShape.circle,
                border: Border.all(color: EncoreColors.white(0.6)),
              ),
            ),
          ),
      ],
    );
  }
}
