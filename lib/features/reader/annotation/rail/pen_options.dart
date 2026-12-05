import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../drawing_presets.dart';
import '../toolbar_parts.dart';

/// Options for the tools that draw in the ink colour (Pencil, Highlighter,
/// Text): the three quick colours and the saved pens. Hold a saved pen to
/// edit it; + makes a new one. An optional [hint] goes under them.
class PenOptions extends StatelessWidget {
  const PenOptions({required this.session, this.hint, super.key});

  final AnnotationSession session;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = session;
    return FrostedPanel(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 300),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (i, c) in quickColors.indexed)
                  ColorDot(
                    color: c,
                    selected: s.preset == null && s.quickColor == i,
                    onTap: () => s.update(() {
                      s.quickColor = i;
                      s.preset = null;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              l10n.annotationSavedPens,
              style: EncoreText.sans(size: 12, color: EncoreColors.white(0.6)),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final (i, p) in AnnotationSession.presets.indexed)
                  Tooltip(
                    message: l10n.penHoldToEdit(p.name),
                    child: PresetSwatch(
                      preset: p,
                      selected: s.preset == i,
                      onTap: () => s.update(() => s.preset = i),
                      onLongPress: () => s.update(() => s.editingPen = i),
                    ),
                  ),
                ToolbarButton(
                  icon: TablerIcons.plus,
                  tooltip: l10n.penNew,
                  color: EncoreColors.amber,
                  onTap: () => s.update(() => s.editingPen = -1),
                ),
              ],
            ),
            if (hint case final h?) ...[
              const SizedBox(height: 8),
              Text(
                h,
                style: EncoreText.sans(
                  size: 12.5,
                  color: EncoreColors.white(0.8),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
