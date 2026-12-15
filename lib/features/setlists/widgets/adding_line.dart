import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../setlist_editor_model.dart';

/// The amber "Adding here" line in the running order while the Scores
/// dropdown is open: new scores go in there. It drags like a row ([index]
/// is its place in the list), and its buttons jump it to the top or bottom.
class AddingLine extends StatelessWidget {
  const AddingLine({required this.model, required this.index, super.key});

  static const height = 36.0;

  final SetlistEditorModel model;
  final int index;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: ReorderableDragStartListener(
      index: index,
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: ColoredBox(
          // Takes presses along the whole line, not just on its parts.
          color: Colors.transparent,
          child: Row(
            children: [
              const SizedBox(
                width: 36,
                child: Center(
                  child: AppIcon(
                    TablerIcons.grip_vertical,
                    size: 15,
                    color: EncoreColors.amber,
                  ),
                ),
              ),
              Flexible(
                child: Text(
                  context.l10n.setlistAddingHere,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    weight: FontWeight.w600,
                    color: EncoreColors.amber,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: Container(
                  height: 2,
                  decoration: BoxDecoration(
                    color: EncoreColors.amber,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
              ),
              if (model.entries.isNotEmpty) ...[
                const SizedBox(width: 8),
                SpotButtons(model: model),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// The same for a narrow window, where the dropdown covers the order:
/// where scores go in, in words, with the same two buttons.
class AddingBar extends StatelessWidget {
  const AddingBar({required this.model, super.key});

  final SetlistEditorModel model;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final spot = model.spot;
    final text = spot == model.entries.length
        ? l10n.setlistAddingBottom
        : spot == 0
        ? l10n.setlistAddingTop
        : switch (model.entries[spot - 1]) {
            SetlistEntry(:final score?) => l10n.setlistAddingAfter(score.title),
            final slot => l10n.setlistAddingAfter(
              slot.note.isEmpty ? l10n.setlistPosition(spot) : slot.note,
            ),
          };
    return Row(
      children: [
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(
              size: TextSize.callout,
              weight: FontWeight.w500,
              color: EncoreColors.amber,
            ),
          ),
        ),
        const SizedBox(width: 8),
        SpotButtons(model: model),
      ],
    );
  }
}

/// Jumps where scores go in to the top or the bottom of the order. The one
/// for where it already is is dimmed.
class SpotButtons extends StatelessWidget {
  const SpotButtons({required this.model, super.key});

  final SetlistEditorModel model;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final end = model.entries.length;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        _button(TablerIcons.arrow_bar_to_up, l10n.setlistSpotTop, 0),
        _button(TablerIcons.arrow_bar_to_down, l10n.setlistSpotBottom, end),
      ],
    );
  }

  Widget _button(IconData icon, String tooltip, int to) {
    final there = model.spot == to;
    return SizedBox(
      width: 40,
      height: 36,
      child: Tap(
        onTap: there ? null : () => model.moveSpot(to),
        tooltip: tooltip,
        radius: 11,
        color: there
            ? EncoreColors.disabledFill
            : EncoreColors.amber.withValues(alpha: 0.15),
        child: Center(
          child: AppIcon(
            icon,
            size: 15,
            color: there ? EncoreColors.disabledText : EncoreColors.amber,
          ),
        ),
      ),
    );
  }
}
