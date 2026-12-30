import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import 'fixed_rows.dart';
import 'score_list_row.dart';
import 'score_sections.dart';

/// The Scores popover's scores as a sliver of compact rows. With
/// [sections], the rows are grouped under sticky headers,
/// each section's group keyed by [sectionKeys] so the index rail can find
/// where it starts.
class ScoreList extends StatefulWidget {
  const ScoreList({
    required this.scores,
    required this.padding,
    required this.onOpen,
    this.onMenu,
    this.leading,
    this.wrapRow,
    this.onLongPress,
    this.openId,
    this.selected,
    this.sections,
    this.sectionKeys = const [],
    this.endInset = 0,
    this.stacked = false,
    super.key,
  });

  final List<Score> scores;

  /// Horizontal padding.
  final double padding;

  /// The score to mark OPEN, if any.
  final int? openId;

  /// In select mode, the selected scores' ids (rows show checkboxes, and
  /// [onOpen] should toggle); null otherwise.
  final Set<int>? selected;
  final ValueChanged<Score> onOpen;

  /// A row was long-pressed, anchored to the row (opens its menu).
  final void Function(Score score, Rect anchor)? onLongPress;

  /// A row's ⋯ button was tapped (see [ScoreListRow.onMenu]).
  final void Function(Score score, Rect anchor)? onMenu;

  /// Starts each row ([ScoreListRow.leading]), e.g. with the setlist
  /// editor's add button. These rows have no ⋯ button.
  final Widget Function(Score score)? leading;

  /// Wraps each built row (e.g. to make it draggable).
  final Widget Function(Score score, Widget row)? wrapRow;
  final List<ScoreSection>? sections;

  /// One key per section, at least as many as [sections].
  final List<GlobalKey> sectionKeys;

  /// Extra right padding, clearing the index rail.
  final double endInset;

  /// Composers under the titles ([ScoreListRow.stacked]).
  final bool stacked;

  @override
  State<ScoreList> createState() => _ScoreListState();
}

class _ScoreListState extends State<ScoreList> {
  /// Measured in the first section, for all of them.
  final _rowHeight = RowHeight();

  @override
  Widget build(BuildContext context) {
    final sections = widget.sections;
    final padding = widget.padding;
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(padding, 0, padding + widget.endInset, 20),
      sliver: sections == null
          ? _rows(widget.scores)
          : SliverMainAxisGroup(
              slivers: [
                for (final (i, section) in sections.indexed)
                  SliverMainAxisGroup(
                    key: widget.sectionKeys[i],
                    slivers: [
                      PinnedHeaderSliver(
                        child: ScoreSectionHeader(label: section.label),
                      ),
                      _rows(section.scores, measure: i == 0),
                    ],
                  ),
              ],
            ),
    );
  }

  /// With [leading], nothing takes up the ⋯ button's space.
  Widget? get _trailing =>
      widget.leading == null ? null : const SizedBox.shrink();

  /// With [measure], a row is laid out to see how tall they all are.
  Widget _rows(List<Score> scores, {bool measure = true}) {
    final ScoreList(:selected, :leading, :onLongPress, :onMenu) = widget;
    return fixedRows(
      count: scores.length,
      gap: 2,
      height: _rowHeight,
      // Marked open: the fullest a row gets.
      prototype: !measure
          ? null
          : scores.isEmpty
          ? const SizedBox()
          : ScoreListRow(
              score: scores.first,
              open: true,
              stacked: widget.stacked,
              selected: selected == null ? null : false,
              onTap: () {},
              onMenu: (_) {},
              leading: leading?.call(scores.first),
              trailing: _trailing,
            ),
      row: (i) {
        final s = scores[i];
        final row = ScoreListRow(
          score: s,
          open: s.id == widget.openId,
          stacked: widget.stacked,
          selected: selected?.contains(s.id),
          onTap: () => widget.onOpen(s),
          onLongPress: switch (onLongPress) {
            final long? => (r) => long(s, r),
            null => null,
          },
          onMenu: switch (onMenu) {
            final menu? => (r) => menu(s, r),
            null => null,
          },
          leading: leading?.call(s),
          trailing: _trailing,
        );
        return widget.wrapRow?.call(s, row) ?? row;
      },
    );
  }
}

/// Sticky header over a section of the score list: a letter or a composer,
/// small and gray at the start of a hairline, so the titles stand out.
class ScoreSectionHeader extends StatelessWidget {
  const ScoreSectionHeader({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    color: EncoreColors.ink,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
    child: LayoutBuilder(
      builder: (context, c) => Row(
        spacing: 8,
        children: [
          // A long composer's name still leaves some line.
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: c.maxWidth * 0.8),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(
                size: TextSize.caption,
                weight: FontWeight.w600,
                height: 14 / TextSize.caption,
                color: EncoreColors.textMuted,
              ),
            ),
          ),
          Expanded(child: Divider(height: 1, color: EncoreColors.divider)),
        ],
      ),
    ),
  );
}
