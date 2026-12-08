import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/open_pill.dart';
import 'select_check.dart';

/// Score row in the Scores popover, on one line: title with its status
/// marks (favorite, annotated) and OPEN pill, then composer, tags, pages
/// and one ⋯ button for the row's actions. The row ends in a single quiet
/// button rather than a toggle and a button on every row.
class ScoreListRow extends StatelessWidget {
  const ScoreListRow({
    required this.score,
    required this.favorite,
    required this.onTap,
    required this.onMenu,
    this.onLongPress,
    this.open = false,
    this.selected,
    super.key,
  });

  final Score score;
  final bool favorite;

  /// Shows the OPEN pill: the score is being read on its own.
  final bool open;

  /// In select mode, whether the row is selected: the row leads with a
  /// checkbox and drops its ⋯ button. Null outside select mode.
  final bool? selected;
  final VoidCallback onTap;

  /// Long-pressing the row, anchored to the row (opens its menu).
  final ValueChanged<Rect>? onLongPress;

  /// Opens the row's actions (favorite, add to setlist), anchored to the
  /// ⋯ button.
  final ValueChanged<Rect> onMenu;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final selected = this.selected;
    return Tap(
      onTap: onTap,
      onLongPress: switch (onLongPress) {
        final long? => () => long(rectOf(context)),
        null => null,
      },
      radius: 10,
      color: selected ?? false
          ? EncoreColors.amber.withValues(alpha: 0.08)
          : Colors.transparent,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 16, 4),
        child: Row(
          children: [
            if (selected != null) ...[
              SelectCheck(selected: selected),
              const SizedBox(width: 12),
            ],
            Expanded(child: _text()),
            if (width >= 768)
              SizedBox(
                width: 220,
                child: Row(
                  spacing: 6,
                  children: [
                    for (final t in [score.era, ...score.tags].take(3))
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: EncoreColors.white(0.07),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          t,
                          style: EncoreText.sans(
                            size: 10.5,
                            color: EncoreColors.white(0.65),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            if (width >= 640)
              SizedBox(
                width: 56,
                child: Text(
                  context.l10n.browsePagesShort(score.pages),
                  textAlign: TextAlign.end,
                  style: EncoreText.sans(
                    size: 12,
                    color: EncoreColors.white(0.5),
                  ),
                ),
              ),
            const SizedBox(width: 8),
            // The button's space stays, so columns don't shift.
            if (selected != null)
              const SizedBox.square(dimension: 36)
            else
              Builder(
                builder: (context) => Tooltip(
                  message: context.l10n.commonMore,
                  child: RoundIconButton(
                    size: 36,
                    iconSize: 15,
                    icon: TablerIcons.dots,
                    background: Colors.transparent,
                    foreground: EncoreColors.white(0.45),
                    onTap: () => onMenu(rectOf(context)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _title() => Text(
    score.title,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: EncoreText.sans(size: 14, weight: FontWeight.w600),
  );

  Widget _openPill() => const Padding(
    padding: EdgeInsetsDirectional.only(start: 8),
    child: OpenPill(compact: true),
  );

  /// Small favorite and annotated marks after the title (status only; the
  /// actions are in the ⋯ menu).
  List<Widget> _marks() => [
    if (favorite)
      const Padding(
        padding: EdgeInsetsDirectional.only(start: 6),
        child: AppIcon(
          TablerIcons.heart_filled,
          size: 11,
          color: EncoreColors.rose,
        ),
      ),
    if (score.annotated)
      const Padding(
        padding: EdgeInsetsDirectional.only(start: 6),
        child: AppIcon(TablerIcons.brush, size: 11, color: EncoreColors.amber),
      ),
  ];

  /// Title, marks and open pill: the title gives way first.
  Widget _titleLine() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(child: _title()),
      ..._marks(),
      if (open) _openPill(),
    ],
  );

  /// Title, then composer, on one line.
  Widget _text() => Row(
    children: [
      Flexible(flex: 3, child: _titleLine()),
      const SizedBox(width: 10),
      Flexible(
        flex: 2,
        child: Text(
          score.composer,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: EncoreText.sans(size: 12, color: EncoreColors.white(0.5)),
        ),
      ),
    ],
  );
}
