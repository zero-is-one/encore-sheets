import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/open_pill.dart';
import '../../../core/widgets/score_cover.dart';
import 'select_check.dart';

/// Score row in the Scores popover: cover, title with its status marks
/// (favorite, annotated) and OPEN pill, composer and catalogue, then pages
/// and one ⋯ button for the row's actions. [compact] drops the cover and
/// puts title and composer on one line. The marks follow the title so both
/// layouts show them, and the row ends in a single quiet button rather
/// than a toggle and a button on every row.
class ScoreListRow extends StatelessWidget {
  const ScoreListRow({
    required this.score,
    required this.favorite,
    required this.onTap,
    required this.onMenu,
    this.compact = false,
    this.open = false,
    this.selected,
    super.key,
  });

  final Score score;
  final bool compact;
  final bool favorite;

  /// Shows the OPEN pill: the score is being read on its own.
  final bool open;

  /// In select mode, whether the row is selected: the row leads with a
  /// checkbox and drops its ⋯ button. Null outside select mode.
  final bool? selected;
  final VoidCallback onTap;

  /// Opens the row's actions (favorite, add to setlist), anchored to the
  /// ⋯ button.
  final ValueChanged<Rect> onMenu;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final selected = this.selected;
    return Tap(
      onTap: onTap,
      radius: compact ? 10 : 16,
      color: selected ?? false
          ? EncoreColors.amber.withValues(alpha: 0.08)
          : Colors.transparent,
      child: Padding(
        padding: compact
            ? const EdgeInsetsDirectional.fromSTEB(12, 4, 16, 4)
            : const EdgeInsetsDirectional.fromSTEB(10, 10, 16, 10),
        child: Row(
          children: [
            if (selected != null) ...[
              SelectCheck(selected: selected),
              SizedBox(width: compact ? 12 : 14),
            ],
            if (!compact) ...[
              SizedBox(width: 48, child: ScoreCover(score: score)),
              const SizedBox(width: 16),
            ],
            Expanded(child: compact ? _compactText() : _text()),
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
            if (width >= 1024)
              SizedBox(
                width: 96,
                child: Text(
                  score.lastOpened(context.l10n),
                  textAlign: TextAlign.end,
                  style: EncoreText.sans(
                    size: 12,
                    color: EncoreColors.white(0.4),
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

  /// Title line over composer and subtitle, and for an item the book it's
  /// in ("Real Book, pp. 42–43").
  Widget _text() => Builder(
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [_titleLine(), _details(context)],
    ),
  );

  Widget _details(BuildContext context) {
    final parent = Library.shared.parentOf(score);
    final l10n = context.l10n;
    final pages = score.from == score.to
        ? l10n.bookmarkPage(score.from + 1)
        : l10n.bookmarkPageRange(score.from + 1, score.to + 1);
    final place = parent == null ? '' : '${parent.title}, $pages';
    return Text(
      [
        score.composer,
        score.subtitle,
        place,
      ].where((t) => t.isNotEmpty).join(' · '),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: EncoreText.sans(size: 12, color: EncoreColors.white(0.5)),
    );
  }

  /// Title, then composer, on one line.
  Widget _compactText() => Row(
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
