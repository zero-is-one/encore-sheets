import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/sample_data/sample_library.dart';
import 'filter_choices.dart';
import 'score_filters.dart';

/// A detail a score can be without, for the Missing filter.
enum MissingDetail {
  composer,
  genre,
  key,
  length;

  bool isMissing(Score s) => switch (this) {
    composer => s.composer.trim().isEmpty,
    genre => s.era.trim().isEmpty,
    key => s.keySignature.trim().isEmpty,
    length => (s.seconds ?? 0) <= 0,
  };

  String label(AppLocalizations l10n) => switch (this) {
    composer => l10n.browseMissingComposer,
    genre => l10n.browseMissingGenre,
    key => l10n.browseMissingKey,
    length => l10n.browseMissingLength,
  };
}

/// The Missing section of the Scores Filters panel: a chip for each detail
/// some of [scores] are without, with how many. Null when none are.
Widget? missingFilterSection({
  required AppLocalizations l10n,
  required List<Score> scores,
  required Set<MissingDetail> selected,
  required ValueChanged<Set<MissingDetail>> onChange,
}) {
  final counts = {
    for (final d in MissingDetail.values) d: scores.where(d.isMissing).length,
  };
  final offered = [
    for (final d in MissingDetail.values)
      if (counts[d]! > 0 || selected.contains(d)) d,
  ];
  if (offered.isEmpty) return null;
  return FilterSection(
    title: l10n.browseFilterMissing,
    stacked: true,
    child: FilterChoices<MissingDetail>(
      options: [
        for (final d in offered)
          (d, l10n.browseMissingCount(d.label(l10n), counts[d]!)),
      ],
      selected: selected,
      onToggle: (d) => onChange(toggled(selected, d)),
    ),
  );
}
