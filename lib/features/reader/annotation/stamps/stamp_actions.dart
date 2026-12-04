import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../ink/ink_edit.dart';
import '../toolbar_parts.dart';
import 'stamp_prefs.dart';

/// How much Smaller and Bigger change a stamp's size.
const stampStep = 1.2;

/// What the Stamps tool offers for a placed stamp it tapped: smaller,
/// bigger, duplicate, delete and recolour, and Back to the palette.
class StampActions extends StatelessWidget {
  const StampActions({required this.session, super.key});

  final AnnotationSession session;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final ink = s.ink;
    final page = s.inkPage;
    if (ink == null || page == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    final items = ink.on(page);
    final sel = s.inkSelection;

    void scale(double f) => ink.setPage(
      page,
      scaleChosen(items, sel, f, aspect: ink.aspectOn(page)),
    );

    void duplicate() {
      final (all, copies) = duplicateChosen(items, sel, const Offset(.03, .02));
      ink.setPage(page, all);
      s.update(() => s.inkSelection = copies);
    }

    void delete() {
      ink.setPage(page, [
        for (final (n, i) in items.indexed)
          if (!sel.contains(n)) i,
      ]);
      s.update(() => s.inkSelection = {});
    }

    final chosen = [
      for (final n in sel)
        if (n < items.length) items[n],
    ];
    final colour = chosen.isEmpty ? null : chosen.first.color;
    return FrostedPanel(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 4,
            runSpacing: 4,
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ToolbarButton(
                icon: TablerIcons.minus,
                tooltip: l10n.annotationStampSmaller,
                onTap: () => scale(1 / stampStep),
              ),
              ToolbarButton(
                icon: TablerIcons.plus,
                tooltip: l10n.annotationStampBigger,
                onTap: () => scale(stampStep),
              ),
              ToolbarButton(
                icon: TablerIcons.copy,
                tooltip: l10n.commonDuplicate,
                onTap: duplicate,
              ),
              ToolbarButton(
                icon: TablerIcons.trash,
                tooltip: l10n.commonDelete,
                color: EncoreColors.rose,
                onTap: delete,
              ),
              const ToolbarDivider(),
              for (final c in stampColors)
                ColorDot(
                  color: c,
                  selected: colour?.toARGB32() == c.toARGB32(),
                  onTap: () => ink.setPage(page, [
                    for (final (n, i) in items.indexed)
                      sel.contains(n) ? i.recoloured(c) : i,
                  ]),
                ),
              const ToolbarDivider(),
              ToolbarPill(
                label: l10n.commonDone,
                onTap: () => s.update(() => s.inkSelection = {}),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            l10n.annotationStampChosenHint,
            textAlign: TextAlign.center,
            style: EncoreText.sans(size: 12, color: EncoreColors.white(0.7)),
          ),
        ],
      ),
    );
  }
}
