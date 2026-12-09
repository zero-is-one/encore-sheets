import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../browse/score_list_row.dart';

/// A piece in the running order: its [slot] in the setlist, its score and
/// its 1-based [number] among the setlist's playable pieces.
typedef SetlistPiece = ({int slot, Score score, int number});

/// The pieces of the title dropdown's running order, as score-list rows
/// led by their number. The open one ([openSlot]) is tinted amber with its
/// OPEN pill, "3 of 8" and a pencil for its details ([onEditScore]); the
/// rest end in their ⋯ menu. In select mode ([selected] not null) rows
/// lead with a check, and, when [onReorder] is given, end in a grip that
/// drags them to a new place.
class SetlistPieceRows extends StatelessWidget {
  const SetlistPieceRows({
    required this.pieces,
    required this.total,
    required this.openSlot,
    required this.onTap,
    required this.onEditScore,
    this.selected,
    this.onLongPress,
    this.onMenu,
    this.onReorder,
    super.key,
  });

  final List<SetlistPiece> pieces;

  /// Playable pieces in the whole setlist (for "3 of 8").
  final int total;
  final int openSlot;
  final Set<int>? selected;
  final ValueChanged<SetlistPiece> onTap;
  final ValueChanged<Score> onEditScore;
  final void Function(SetlistPiece piece, Rect anchor)? onLongPress;
  final void Function(SetlistPiece piece, Rect anchor)? onMenu;

  /// Moves the piece at [pieces] index `from` to index `to` (where it
  /// ends up). Null: no grips.
  final ReorderCallback? onReorder;

  @override
  Widget build(BuildContext context) {
    return SliverReorderableList(
      itemCount: pieces.length,
      onReorderItem: onReorder ?? (_, _) {},
      proxyDecorator: (child, _, _) => Material(
        type: MaterialType.transparency,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: EncoreColors.row,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: EncoreColors.amber.withValues(alpha: 0.4),
            ),
            boxShadow: const [
              BoxShadow(color: Color(0x66000000), blurRadius: 16),
            ],
          ),
          child: child,
        ),
      ),
      itemBuilder: (context, i) => Padding(
        key: ValueKey(pieces[i].slot),
        padding: const EdgeInsets.only(bottom: 2),
        child: _row(context, i),
      ),
    );
  }

  Widget _row(BuildContext context, int i) {
    final piece = pieces[i];
    final selected = this.selected;
    final open = piece.slot == openSlot;
    final menu = onMenu;
    final long = onLongPress;
    return ScoreListRow(
      score: piece.score,
      open: open,
      tinted: open && selected == null,
      leading: _Number(number: piece.number, open: open),
      selected: selected?.contains(piece.slot),
      onTap: () => onTap(piece),
      onLongPress: long == null ? null : (r) => long(piece, r),
      onMenu: open || menu == null ? null : (r) => menu(piece, r),
      trailing: selected != null
          ? onReorder == null
                ? null
                : ReorderableDragStartListener(index: i, child: const _Grip())
          : open
          ? _OpenEnd(
              position: context.l10n.setlistOpenPosition(piece.number, total),
              onEdit: () => onEditScore(piece.score),
            )
          : null,
    );
  }
}

/// The piece's number in the running order, amber for the open one.
class _Number extends StatelessWidget {
  const _Number({required this.number, required this.open});

  final int number;
  final bool open;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 28,
    child: Text(
      '$number',
      style: EncoreText.sans(
        size: 11.5,
        weight: open ? FontWeight.w600 : FontWeight.w400,
        color: open ? EncoreColors.amber : EncoreColors.white(0.45),
      ),
    ),
  );
}

/// The open piece's row end: "3 of 8", then the amber pencil that opens
/// its details.
class _OpenEnd extends StatelessWidget {
  const _OpenEnd({required this.position, required this.onEdit});

  final String position;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 10,
    children: [
      Text(
        position,
        style: EncoreText.sans(
          size: 11,
          weight: FontWeight.w600,
          color: EncoreColors.amber,
        ),
      ),
      Tooltip(
        message: context.l10n.browseEditDetails,
        child: RoundIconButton(
          size: 36,
          iconSize: 15,
          icon: TablerIcons.pencil,
          background: EncoreColors.amber.withValues(alpha: 0.12),
          foreground: EncoreColors.amber,
          onTap: onEdit,
        ),
      ),
    ],
  );
}

/// Drag handle at a row's end in select mode.
class _Grip extends StatelessWidget {
  const _Grip();

  @override
  Widget build(BuildContext context) {
    final label = context.l10n.setlistDragToReorder;
    return Tooltip(
      message: label,
      child: Semantics(
        label: label,
        child: MouseRegion(
          cursor: SystemMouseCursors.grab,
          child: SizedBox.square(
            dimension: 36,
            child: Center(
              child: AppIcon(
                TablerIcons.grip_vertical,
                size: 15,
                color: EncoreColors.white(0.4),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
