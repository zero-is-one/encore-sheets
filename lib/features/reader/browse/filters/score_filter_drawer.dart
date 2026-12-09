import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/models/score.dart';
import '../../../../core/models/tag_group.dart';
import '../../../../core/theme/tag_group_colors.dart';
import '../../../library/tag_groups/tag_groups_link.dart';
import '../score_sections.dart';
import 'created_filter_section.dart';
import 'filter_choices.dart';
import 'filter_header_controls.dart';
import 'length_filter_section.dart';
import 'score_filters.dart';

/// How many of [items] have each value [of] gives.
Map<String, int> valueCounts<E>(
  Iterable<E> items,
  Iterable<String> Function(E) of,
) {
  final counts = <String, int>{};
  for (final e in items) {
    for (final v in of(e).toSet()) {
      counts[v] = (counts[v] ?? 0) + 1;
    }
  }
  return counts;
}

String scoreStatusLabel(AppLocalizations l10n, ScoreStatus s) => switch (s) {
  ScoreStatus.annotated => l10n.browseFilterAnnotated,
  ScoreStatus.notPlayedRecently => l10n.browseFilterNotPlayed,
  ScoreStatus.neverOpened => l10n.browseFilterNeverOpened,
};

String _dots(int d) => '●' * d;

String _stars(int r) => r == 5 ? '★ 5' : '★ $r+';

/// The Scores Filters panel's sections, offering the values found in
/// [scores] (the whole library). Each of the library's tag [groups] gets
/// a section of its tags before Tags, which keeps the rest. Then
/// [onManageGroups], when given, is a link to edit the groups.
List<Widget> scoreFilterSections({
  required AppLocalizations l10n,
  required List<Score> scores,
  required ScoreFilters filters,
  required ValueChanged<ScoreFilters> onChange,
  List<TagGroup> groups = const [],
  VoidCallback? onManageGroups,
}) {
  final f = filters;
  final tagCounts = valueCounts(scores, (s) => s.tags);
  bool grouped(String t) => groups.any((g) => g.has(t));
  final genres = {
    for (final s in scores)
      if (s.era.isNotEmpty) s.era,
  }.toList()..sort(compareIndexed);
  final composers = {
    for (final s in scores)
      if (s.composer.trim().isNotEmpty) s.composer,
  }.toList()..sort((a, b) => compareIndexed(_surname(a), _surname(b)));
  final tags = {for (final s in scores) ...s.tags}.toList()
    ..sort(compareIndexed);
  final loose = [
    for (final t in tags)
      if (!grouped(t)) t,
  ];
  final byGroup = {
    for (final g in groups)
      g.uid: [
        for (final t in tags)
          if (g.has(t)) t,
      ],
  };

  List<(String, String)> plain(List<String> xs) => [for (final x in xs) (x, x)];
  final longest = scores.fold(0, (m, s) => s.minutes > m ? s.minutes : m);

  return [
    if (genres.isNotEmpty)
      FilterSection(
        title: l10n.browseFilterGenre,
        child: FilterChoices(
          options: plain(genres),
          selected: f.genres,
          counts: valueCounts(scores, (s) => [s.era]),
          onToggle: (g) => onChange(f.copyWith(genres: toggled(f.genres, g))),
        ),
      ),
    if (composers.isNotEmpty)
      FilterSection(
        title: l10n.browseFieldComposer,
        child: FilterChoices(
          options: plain(composers),
          selected: f.composers,
          counts: valueCounts(scores, (s) => [s.composer]),
          onToggle: (c) =>
              onChange(f.copyWith(composers: toggled(f.composers, c))),
        ),
      ),
    FilterSection(
      title: l10n.browseFieldDifficulty,
      child: FilterChoices(
        options: [
          for (final d in [1, 2, 3]) (d, _dots(d)),
        ],
        selected: f.difficulties,
        onToggle: (d) =>
            onChange(f.copyWith(difficulties: toggled(f.difficulties, d))),
      ),
    ),
    FilterSection(
      title: l10n.browseFieldRating,
      child: FilterChoices(
        options: [
          for (final r in [3, 4, 5]) (r, _stars(r)),
        ],
        selected: {f.minRating},
        onToggle: (r) =>
            onChange(f.copyWith(minRating: f.minRating == r ? 0 : r)),
      ),
    ),
    LengthFilterSection(
      value: f.length,
      bands: scoreLengthBands,
      longest: longest < 15 ? 15 : longest,
      onChange: (l) => onChange(
        l == null ? f.copyWith(clearLength: true) : f.copyWith(length: l),
      ),
    ),
    CreatedFilterSection(
      value: f.created,
      added: [for (final s in scores) s.addedAt],
      onChange: (c) => onChange(
        c == null ? f.copyWith(clearCreated: true) : f.copyWith(created: c),
      ),
    ),
    FilterSection(
      title: l10n.browseFilterStatus,
      child: FilterChoices(
        options: [
          for (final s in ScoreStatus.values) (s, scoreStatusLabel(l10n, s)),
        ],
        selected: f.status,
        onToggle: (s) => onChange(f.copyWith(status: toggled(f.status, s))),
      ),
    ),
    for (final g in groups)
      if (byGroup[g.uid]!.isNotEmpty)
        FilterSection(
          title: g.name,
          dot: tagGroupColor(g.color),
          child: FilterChoices<String>(
            options: plain(byGroup[g.uid]!),
            selected: f.grouped[g.uid] ?? const {},
            counts: tagCounts,
            onToggle: (t) => onChange(toggledInGroup(f, g.uid, t)),
          ),
        ),
    if (loose.isNotEmpty)
      FilterSection(
        title: l10n.browseFilterTags,
        child: FilterChoices(
          options: plain(loose),
          selected: f.tags,
          counts: tagCounts,
          onToggle: (t) => onChange(f.copyWith(tags: toggled(f.tags, t))),
        ),
      ),
    if (onManageGroups != null && tags.isNotEmpty)
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TagGroupsLink(
          label: groups.isEmpty ? l10n.tagGroupsStart : l10n.tagGroupsManage,
          onTap: onManageGroups,
        ),
      ),
  ];
}

/// One removable chip per filter group that is on (each status on its
/// own).
List<ActiveFilter> scoreActiveFilters({
  required AppLocalizations l10n,
  required ScoreFilters filters,
  required ValueChanged<ScoreFilters> onChange,
}) {
  final f = filters;
  return [
    if (f.genres.isNotEmpty)
      (
        label: f.genres.join(', '),
        onRemove: () => onChange(f.copyWith(genres: {})),
      ),
    if (f.composers.isNotEmpty)
      (
        label: f.composers.join(', '),
        onRemove: () => onChange(f.copyWith(composers: {})),
      ),
    if (f.difficulties.isNotEmpty)
      (
        label:
            '${l10n.browseFieldDifficulty} '
            '${(f.difficulties.toList()..sort()).map(_dots).join(', ')}',
        onRemove: () => onChange(f.copyWith(difficulties: {})),
      ),
    if (f.minRating > 0)
      (
        label: _stars(f.minRating),
        onRemove: () => onChange(f.copyWith(minRating: 0)),
      ),
    if (f.length case final b?)
      (
        label: lengthFilterLabel(l10n, b),
        onRemove: () => onChange(f.copyWith(clearLength: true)),
      ),
    if (f.created case final c?)
      (
        label: l10n.browseFilterCreatedChip(
          createdFilterLabel(l10n, c, DateTime.now()),
        ),
        onRemove: () => onChange(f.copyWith(clearCreated: true)),
      ),
    for (final s in ScoreStatus.values)
      if (f.status.contains(s))
        (
          label: scoreStatusLabel(l10n, s),
          onRemove: () => onChange(f.copyWith(status: toggled(f.status, s))),
        ),
    for (final MapEntry(key: uid, value: picked) in f.grouped.entries)
      if (picked.isNotEmpty)
        (
          label: picked.join(', '),
          onRemove: () =>
              onChange(f.copyWith(grouped: {...f.grouped}..remove(uid))),
        ),
    if (f.tags.isNotEmpty)
      (
        label: f.tags.join(', '),
        onRemove: () => onChange(f.copyWith(tags: {})),
      ),
  ];
}

String _surname(String composer) => composer.trim().split(' ').last;
