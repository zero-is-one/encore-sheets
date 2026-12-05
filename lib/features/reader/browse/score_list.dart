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
class ScoreList extends StatelessWidget {
  const ScoreList({
    required this.scores,
    required this.padding,
    required this.favorites,
    required this.onOpen,
    required this.onMenu,
    this.onLongPress,
    this.openId,
    this.selected,
    this.sections,
    this.sectionKeys = const [],
    this.endInset = 0,
    super.key,
  });

  final List<Score> scores;

  /// Horizontal padding.
  final double padding;
  final Set<int> favorites;

  /// The score to mark OPEN, if any.
  final int? openId;

  /// In select mode, the selected scores' ids (rows show checkboxes, and
  /// [onOpen] should toggle); null otherwise.
  final Set<int>? selected;
  final ValueChanged<Score> onOpen;

  /// A row was long-pressed, anchored to the row (opens its menu).
  final void Function(Score score, Rect anchor)? onLongPress;

  /// A row's ⋯ button was tapped (see [ScoreListRow.onMenu]).
  final void Function(Score score, Rect anchor) onMenu;
  final List<ScoreSection>? sections;

  /// One key per section, at least as many as [sections].
  final List<GlobalKey> sectionKeys;

  /// Extra right padding, clearing the index rail.
  final double endInset;

  @override
  Widget build(BuildContext context) {
    final sections = this.sections;
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(padding, 0, padding + endInset, 20),
      sliver: sections == null
          ? _rows(scores)
          : SliverMainAxisGroup(
              slivers: [
                for (final (i, section) in sections.indexed)
                  SliverMainAxisGroup(
                    key: sectionKeys[i],
                    slivers: [
                      PinnedHeaderSliver(
                        child: ScoreSectionHeader(label: section.label),
                      ),
                      _rows(section.scores),
                    ],
                  ),
              ],
            ),
    );
  }

  Widget _rows(List<Score> scores) {
    final selected = this.selected;
    return fixedRows(
      count: scores.length,
      gap: 2,
      // Marked open and favorite: the fullest a row gets.
      prototype: scores.isEmpty
          ? const SizedBox()
          : ScoreListRow(
              score: scores.first,
              favorite: true,
              open: true,
              selected: selected == null ? null : false,
              onTap: () {},
              onMenu: (_) {},
            ),
      row: (i) {
        final s = scores[i];
        return ScoreListRow(
          score: s,
          favorite: favorites.contains(s.id),
          open: s.id == openId,
          selected: selected?.contains(s.id),
          onTap: () => onOpen(s),
          onLongPress: switch (onLongPress) {
            final long? => (r) => long(s, r),
            null => null,
          },
          onMenu: (r) => onMenu(s, r),
        );
      },
    );
  }
}

/// Sticky header over a section of the score list: a letter or a composer.
class ScoreSectionHeader extends StatelessWidget {
  const ScoreSectionHeader({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    color: EncoreColors.ink,
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
    child: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: EncoreText.sans(
        size: 12,
        weight: FontWeight.w600,
        color: EncoreColors.amber,
      ),
    ),
  );
}
