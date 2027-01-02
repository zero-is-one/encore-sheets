import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../browse/drag_select.dart';
import '../browse/score_info_line.dart';
import '../browse/score_list_row.dart';

/// A piece in the running order: its [slot] in the setlist, its score and
/// its 1-based [number] among the setlist's playable pieces.
typedef SetlistPiece = ({int slot, Score score, int number});

/// The pieces of the title dropdown's running order, as score-list rows
/// led by their number, with a second line of what their details say
/// ([ScoreInfoLine]); the ones before the open piece are dimmed. The open
/// one ([openSlot]) has a white bar and tint with its OPEN pill; every row ends in its ⋯ menu. In select mode ([selected] not
/// null) rows lead with a check, and, when [onReorder] is given, before it a
/// grip that drags them to a new place.
class SetlistPieceRows extends StatelessWidget {
  const SetlistPieceRows({
    required this.pieces,
    required this.openSlot,
    required this.onTap,
    this.selected,
    this.drag,
    this.onMenu,
    this.onReorder,
    super.key,
  });

  final List<SetlistPiece> pieces;
  final int openSlot;
  final Set<int>? selected;

  /// Selects by holding a row and dragging over others.
  final DragSelect<int>? drag;
  final ValueChanged<SetlistPiece> onTap;
  final void Function(SetlistPiece piece, Rect anchor)? onMenu;

  /// Moves the piece at [pieces] index `from` to index `to` (where it
  /// ends up). Null: no grips.
  final ReorderCallback? onReorder;

  @override
  Widget build(BuildContext context) {
    // Every row is as tall as the first, so a long setlist knows where
    // each piece is without building it.
    return SliverReorderableList(
      prototypeItem: pieces.isEmpty ? null : _spaced(_row(context, 0)),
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
              BoxShadow(color: EncoreColors.scrimLight, blurRadius: 16),
            ],
          ),
          child: child,
        ),
      ),
      itemBuilder: (context, i) =>
          _spaced(_dragRow(context, i), key: ValueKey(pieces[i].slot)),
    );
  }

  Widget _spaced(Widget row, {Key? key}) =>
      Padding(key: key, padding: const EdgeInsets.only(bottom: 2), child: row);

  Widget _dragRow(BuildContext context, int i) {
    final row = _row(context, i);
    final drag = this.drag;
    if (drag == null) return row;
    return DragSelectRow(
      drag: drag,
      id: pieces[i].slot,
      start: onReorder == null ? 0 : _Grip.size,
      child: row,
    );
  }

  Widget _row(BuildContext context, int i) {
    final piece = pieces[i];
    final selected = this.selected;
    final open = piece.slot == openSlot;
    final menu = onMenu;
    final grip = selected == null || onReorder == null
        ? null
        : ReorderableDragStartListener(index: i, child: const _Grip());
    return ScoreListRow(
      score: piece.score,
      open: open,
      tinted: open && selected == null,
      played: selected == null && piece.slot < openSlot,
      info: ScoreInfoLine(score: piece.score),
      grip: grip,
      leading: _Number(number: piece.number, open: open),
      selected: selected?.contains(piece.slot),
      onTap: () => onTap(piece),
      onMenu: menu == null ? null : (r) => menu(piece, r),
      trailing: grip == null ? null : const SizedBox.shrink(),
    );
  }
}

/// The piece's number in the running order, white for the open one.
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
        size: TextSize.caption,
        weight: open ? FontWeight.w600 : FontWeight.w400,
        color: open ? EncoreColors.here : EncoreColors.textMuted,
      ),
    ),
  );
}

/// Drag handle at a row's start in select mode.
class _Grip extends StatelessWidget {
  const _Grip();

  static const size = 36.0;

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
            dimension: size,
            child: Center(
              child: AppIcon(
                TablerIcons.grip_vertical,
                size: 15,
                color: EncoreColors.textMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
