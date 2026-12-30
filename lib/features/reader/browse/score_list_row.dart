import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/here_bar.dart';
import '../../../core/widgets/open_pill.dart';
import 'score_tags.dart';
import 'select_check.dart';

/// Score row in the Scores popover, on one line (two with [info] or
/// [stacked]): title
/// with its OPEN pill, then composer, tags, pages
/// and one ⋯ button for the row's actions. The row ends in a single quiet
/// button rather than a toggle and a button on every row.
class ScoreListRow extends StatelessWidget {
  const ScoreListRow({
    required this.score,
    required this.onTap,
    this.onMenu,
    this.trailing,
    this.onLongPress,
    this.open = false,
    this.tinted = false,
    this.played = false,
    this.info,
    this.stacked = false,
    this.grip,
    this.leading,
    this.selected,
    super.key,
  });

  final Score score;

  /// Shows the OPEN pill: the score is being read on its own.
  final bool open;

  /// White bar and tint: the piece being read in a setlist's running
  /// order.
  final bool tinted;

  /// Dims the title: a piece already played in a setlist's running order.
  final bool played;

  /// A second line under the title ([ScoreInfoLine]), in place of the
  /// composer, tags and pages columns.
  final Widget? info;

  /// The composer goes under the title, so both have the row's width.
  final bool stacked;

  /// Starts the row, before the checkbox (36 wide): the handle that drags
  /// a setlist's piece.
  final Widget? grip;

  /// Shown before the title (after the checkbox), e.g. the piece's number
  /// in a setlist or the setlist editor's add button.
  final Widget? leading;

  /// In select mode, whether the row is selected: the row leads with a
  /// checkbox and drops its ⋯ button. Null outside select mode.
  final bool? selected;
  final VoidCallback onTap;

  /// Long-pressing the row, anchored to the row (opens its menu).
  final ValueChanged<Rect>? onLongPress;

  /// Opens the row's actions (add to setlist, edit, …), anchored to the
  /// ⋯ button.
  final ValueChanged<Rect>? onMenu;

  /// Ends the row in place of the ⋯ button and its space.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final selected = this.selected;
    final info = this.info;
    return Tap(
      onTap: onTap,
      onLongPress: switch (onLongPress) {
        final long? => () => long(rectOf(context)),
        null => null,
      },
      radius: 10,
      color: selected ?? false
          ? EncoreColors.amber.withValues(alpha: 0.14)
          : tinted
          ? EncoreColors.hereFill
          : Colors.transparent,
      child: HereBar(
        here: tinted,
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            grip == null ? 12 : 0,
            4,
            16,
            4,
          ),
          child: Row(
            children: [
              ?grip,
              if (selected != null) ...[
                SelectCheck(selected: selected),
                const SizedBox(width: 12),
              ],
              ?leading,
              Expanded(
                child: info == null
                    ? stacked
                          ? _stackedText()
                          : _text()
                    : Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 3,
                          children: [_titleLine(), info],
                        ),
                      ),
              ),
              if (info == null && width >= 768)
                SizedBox(
                  width: 220,
                  child: Row(
                    spacing: 6,
                    children: [
                      for (final (text, dot) in scoreTags(score).take(3))
                        ScoreTag(text: text, dot: dot),
                    ],
                  ),
                ),
              if (info == null && width >= 640)
                SizedBox(
                  width: 56,
                  child: Text(
                    context.l10n.browsePagesShort(score.pages),
                    textAlign: TextAlign.end,
                    style: EncoreText.sans(
                      size: TextSize.footnote,
                      color: EncoreColors.textMuted,
                    ),
                  ),
                ),
              const SizedBox(width: 8),
              // The button's space stays, so columns don't shift.
              if (trailing case final t?)
                t
              else if (selected != null || onMenu == null)
                const SizedBox.square(dimension: 36)
              else
                Builder(
                  builder: (context) => RoundIconButton(
                    tooltip: context.l10n.commonMore,
                    size: 36,
                    iconSize: 15,
                    icon: TablerIcons.dots,
                    background: Colors.transparent,
                    foreground: EncoreColors.textMuted,
                    onTap: () => onMenu!(rectOf(context)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _title() => Text(
    score.title,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: EncoreText.sans(
      size: TextSize.body,
      weight: FontWeight.w600,
      color: tinted
          ? EncoreColors.here
          : played
          ? EncoreColors.textTertiary
          : null,
    ),
  );

  Widget _openPill() => const Padding(
    padding: EdgeInsetsDirectional.only(start: 8),
    child: OpenPill(compact: true),
  );

  /// Title and open pill: the title gives way first.
  Widget _titleLine() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(child: _title()),
      if (open) _openPill(),
    ],
  );

  /// Title, then composer, on one line.
  Widget _text() => Row(
    children: [
      Flexible(flex: 3, child: _titleLine()),
      const SizedBox(width: 10),
      Flexible(flex: 2, child: _composer()),
    ],
  );

  Widget _stackedText() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [_titleLine(), _composer()],
    ),
  );

  Widget _composer() => Text(
    score.composer,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: EncoreText.sans(
      size: TextSize.footnote,
      color: EncoreColors.textMuted,
    ),
  );
}
