import 'package:flutter/foundation.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../reader/marks/cover_markings.dart';

/// Whether drags start on press (mouse) rather than on long press (touch).
bool get _pointerDrag => switch (defaultTargetPlatform) {
  TargetPlatform.windows ||
  TargetPlatform.macOS ||
  TargetPlatform.linux => true,
  _ => false,
};

/// A library score in the editor: cover, title, composer and length, and
/// + to add it ([added] shows a check instead). Drag it into the running
/// order to insert it at a position; the drag data is the score id.
class LibraryRow extends StatelessWidget {
  const LibraryRow({
    required this.score,
    required this.added,
    required this.onAdd,
    this.draggable = true,
    super.key,
  });

  final Score score;
  final bool added;
  final VoidCallback onAdd;
  final bool draggable;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final row = _row(l10n);
    if (!draggable) return row;
    final feedback = Material(
      color: Colors.transparent,
      child: FrostedPanel(
        width: 280,
        padding: EdgeInsets.zero,
        child: _row(l10n),
      ),
    );
    final faded = Opacity(opacity: 0.4, child: row);
    return _pointerDrag
        ? Draggable<int>(
            data: score.id,
            feedback: feedback,
            childWhenDragging: faded,
            child: row,
          )
        : LongPressDraggable<int>(
            data: score.id,
            feedback: feedback,
            childWhenDragging: faded,
            child: row,
          );
  }

  Widget _row(AppLocalizations l10n) => Tap(
    onTap: added ? null : onAdd,
    child: Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 8, 8),
      child: Row(
        children: [
          SizedBox(width: 34, child: MarkedScoreCover(score: score)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  score.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(size: 13.5, weight: FontWeight.w600),
                ),
                Text(
                  score.composer,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: 12,
                    color: EncoreColors.white(0.5),
                  ),
                ),
              ],
            ),
          ),
          Text(
            l10n.setlistMinutes(score.minutes),
            style: EncoreText.sans(size: 12, color: EncoreColors.white(0.45)),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: added ? l10n.setlistInSetlist : l10n.setlistAddTo,
            child: RoundIconButton(
              key: ValueKey('add-${score.id}'),
              size: 34,
              iconSize: 14,
              icon: added ? TablerIcons.check : TablerIcons.plus,
              background: added
                  ? EncoreColors.amber.withValues(alpha: 0.15)
                  : EncoreColors.white(0.07),
              foreground: added ? EncoreColors.amber : Colors.white,
              onTap: added ? null : onAdd,
            ),
          ),
        ],
      ),
    ),
  );
}
