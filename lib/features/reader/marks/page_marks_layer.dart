import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'score_marks.dart';
import 'split_line.dart';

/// Marks drawn over one page, in page fractions so they follow the page at
/// any size: jump-link markers (tap to jump, [onJump]), on-page buttons
/// (tap to run, [onButton]) and, with [halfPage], the half-page split line.
/// While [editButtons] is on, buttons can be dragged and tapping one
/// selects it ([onEditButton]) instead of running it.
class PageMarksLayer extends StatelessWidget {
  const PageMarksLayer({
    required this.marks,
    required this.page,
    required this.halfPage,
    required this.onJump,
    required this.onButton,
    this.editButtons = false,
    this.selectedButton,
    this.onEditButton,
    super.key,
  });

  final ScoreMarks marks;

  /// 0-based page.
  final int page;
  final bool halfPage;
  final ValueChanged<JumpLink> onJump;
  final ValueChanged<PageButton> onButton;
  final bool editButtons;
  final PageButton? selectedButton;
  final ValueChanged<PageButton>? onEditButton;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: marks,
      builder: (context, _) => LayoutBuilder(
        builder: (context, box) {
          final size = box.biggest;
          final k = (size.width / 600).clamp(0.6, 1.6);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              if (halfPage) SplitLine(marks: marks, page: page, scale: k),
              for (final l in marks.links)
                if (l.from == page)
                  _at(
                    size,
                    l.at,
                    _Chip(
                      icon: TablerIcons.link,
                      label: context.l10n.marksJumpChip(l.label, l.to + 1),
                      color: EncoreColors.amber,
                      scale: k,
                      onTap: () => onJump(l),
                    ),
                  ),
              for (final b in marks.buttons)
                if (b.page == page) _button(size, b, k),
            ],
          );
        },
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

  Widget _button(Size size, PageButton b, double k) {
    final chip = _Chip(
      icon: _icon(b.action),
      label: b.label,
      color: b.color,
      scale: k,
      selected: editButtons && identical(b, selectedButton),
      dashed: editButtons,
      onTap: () => editButtons ? onEditButton?.call(b) : onButton(b),
    );
    if (!editButtons) return _at(size, b.at, chip);
    return _at(
      size,
      b.at,
      GestureDetector(
        onPanUpdate: (d) {
          b.at = Offset(
            (b.at.dx + d.delta.dx / size.width).clamp(0.02, 0.98),
            (b.at.dy + d.delta.dy / size.height).clamp(0.02, 0.98),
          );
          marks.changed();
        },
        child: chip,
      ),
    );
  }

  static IconData _icon(ButtonAction a) => switch (a) {
    ButtonAction.nextPiece => TablerIcons.player_track_next,
    ButtonAction.previousPiece => TablerIcons.player_track_prev,
    ButtonAction.metronome || ButtonAction.tempo => TablerIcons.metronome,
    ButtonAction.pitch => TablerIcons.music,
    ButtonAction.audio => TablerIcons.player_play,
    ButtonAction.page => TablerIcons.file,
    ButtonAction.website => TablerIcons.world,
  };
}

/// A small coloured marker chip with an icon and label.
class _Chip extends StatelessWidget {
  const _Chip({
    required this.icon,
    required this.label,
    required this.color,
    required this.scale,
    required this.onTap,
    this.selected = false,
    this.dashed = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final double scale;
  final VoidCallback onTap;
  final bool selected;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: 9 * scale,
          vertical: 5 * scale,
        ),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(8 * scale),
          border: Border.all(
            color: selected ? EncoreColors.ink : color,
            width: selected ? 2.5 : (dashed ? 1.5 : 1),
          ),
          boxShadow: selected
              ? [BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 8)]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(icon, size: 11 * scale, color: _ink(color)),
            SizedBox(width: 5 * scale),
            Text(
              label,
              style: EncoreText.sans(
                size: 12 * scale,
                weight: FontWeight.w600,
                color: _ink(color),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// A darker shade of [c] that reads on paper.
  static Color _ink(Color c) => Color.lerp(c, Colors.black, 0.45)!;
}
