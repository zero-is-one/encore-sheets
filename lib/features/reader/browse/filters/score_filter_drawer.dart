import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/sample_data/sample_library.dart';
import '../../../../core/theme/category_colors.dart';
import '../../../../core/values/value_match.dart';
import '../../../../core/values/value_vocab.dart';
import '../../../library/categories/categories_link.dart';
import '../score_sections.dart';
import 'created_filter_section.dart';
import 'edit_fields.dart';
import 'filter_choices.dart';
import 'filter_header_controls.dart';
import 'level_choices.dart';
import 'missing_filter.dart';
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

String _dots(int d) => '●' * d;

/// The Scores Filters panel's sections, offering the values found in
/// [scores] (the whole library). Each of the library's [categories] gets
/// a section of the values its scores have, in the category's order,
/// before Tags. [onEdit], when given, opens the Fields window: Edit on the
/// title line of Genre, Composer, Tags and each category, and the Add
/// categories link at the end.
List<Widget> scoreFilterSections({
  required AppLocalizations l10n,
  required List<Score> scores,
  required ScoreFilters filters,
  required ValueChanged<ScoreFilters> onChange,
  List<ScoreCategory> categories = const [],
  EditFields? onEdit,
}) {
  final f = filters;
  final tagCounts = valueCounts(scores, (s) => s.tags);
  final genreCounts = valueCounts(scores, (s) => s.genres);
  final genres = genreCounts.keys.toList()..sort(compareIndexed);
  final composerCounts = valueCounts(scores, (s) => s.composers);
  final composers = composerCounts.keys.toList()
    ..sort((a, b) => compareIndexed(_surname(a), _surname(b)));
  final tags = {for (final s in scores) ...s.tags}.toList()
    ..sort(compareIndexed);
  final lib = Library.shared;
  // Counted under the category's spelling: another library's may differ.
  Map<String, int> countsIn(ScoreCategory c) {
    final spelled = {for (final v in c.values) foldValue(v): v};
    return valueCounts(
      scores,
      (s) => lib
          .categoryValuesOf(s, c.uid)
          .map((v) => spelled.putIfAbsent(foldValue(v), () => v)),
    );
  }

  final categoryCounts = {for (final c in categories) c.uid: countsIn(c)};
  // A category's values its scores have, in its order (then any a score
  // has that the category no longer lists).
  List<String> used(ScoreCategory c) {
    final counts = categoryCounts[c.uid]!;
    final listed = [
      for (final v in c.values)
        if (counts.containsKey(v)) v,
    ];
    return [
      ...listed,
      for (final v in counts.keys)
        if (!listed.any((l) => sameValue(l, v))) v,
    ];
  }

  VoidCallback? edit({ValueKind? field, String? category}) =>
      onEdit == null ? null : () => onEdit(field: field, category: category);

  List<(String, String)> plain(List<String> xs) => [for (final x in xs) (x, x)];

  return [
    if (genres.isNotEmpty)
      FilterSection(
        title: l10n.browseFilterGenre,
        stacked: true,
        onEdit: edit(field: ValueKind.genres),
        child: FilterChoices(
          options: plain(genres),
          selected: f.genres,
          counts: genreCounts,
          onToggle: (g) => onChange(f.copyWith(genres: toggled(f.genres, g))),
        ),
      ),
    if (composers.isNotEmpty)
      FilterSection(
        title: l10n.browseFieldComposer,
        stacked: true,
        onEdit: edit(field: ValueKind.composers),
        child: FilterChoices(
          options: plain(composers),
          selected: f.composers,
          counts: composerCounts,
          onToggle: (c) =>
              onChange(f.copyWith(composers: toggled(f.composers, c))),
        ),
      ),
    CreatedFilterSection(
      value: f.created,
      added: [for (final s in scores) s.addedAt],
      onChange: (c) => onChange(
        c == null ? f.copyWith(clearCreated: true) : f.copyWith(created: c),
      ),
    ),
    for (final c in categories)
      if (used(c) case final values when values.isNotEmpty)
        FilterSection(
          title: c.name,
          dot: categoryColor(c.color),
          stacked: true,
          onEdit: edit(category: c.uid),
          child: FilterChoices<String>(
            options: plain(values),
            selected: f.categories[c.uid] ?? const {},
            counts: categoryCounts[c.uid],
            onToggle: (v) => onChange(toggledInCategory(f, c.uid, v)),
          ),
        ),
    if (tags.isNotEmpty)
      FilterSection(
        title: l10n.browseFilterTags,
        stacked: true,
        onEdit: edit(field: ValueKind.tags),
        child: FilterChoices(
          options: plain(tags),
          selected: f.tags,
          counts: tagCounts,
          onToggle: (t) => onChange(f.copyWith(tags: toggled(f.tags, t))),
        ),
      ),
    FilterSection(
      title: l10n.browseFieldDifficulty,
      child: DifficultyChoices(
        selected: f.difficulties,
        onToggle: (d) =>
            onChange(f.copyWith(difficulties: toggled(f.difficulties, d))),
      ),
    ),
    FilterSection(
      title: l10n.browseFieldRating,
      child: RatingChoices(
        selected: f.ratings,
        onToggle: (r) => onChange(f.copyWith(ratings: toggled(f.ratings, r))),
      ),
    ),
    ?missingFilterSection(
      l10n: l10n,
      scores: scores,
      selected: f.missing,
      onChange: (m) => onChange(f.copyWith(missing: m)),
    ),
    if (edit() case final add?)
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: CategoriesLink(label: l10n.categoriesStart, onTap: add),
      ),
  ];
}

/// One removable chip per filter group that is on.
List<ActiveFilter> scoreActiveFilters({
  required AppLocalizations l10n,
  required ScoreFilters filters,
  required ValueChanged<ScoreFilters> onChange,
}) {
  final f = filters;
  return [
    if (f.justAdded != null)
      (
        label: l10n.browseFilterJustAdded,
        onRemove: () => onChange(f.copyWith(clearJustAdded: true)),
      ),
    if (f.missing.isNotEmpty)
      (
        label: [
          for (final d in MissingDetail.values)
            if (f.missing.contains(d)) d.label(l10n),
        ].join(', '),
        onRemove: () => onChange(f.copyWith(missing: {})),
      ),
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
    if (f.ratings.isNotEmpty)
      (
        label: (f.ratings.toList()..sort()).map(starsLabel).join(', '),
        onRemove: () => onChange(f.copyWith(ratings: {})),
      ),
    if (f.created case final c?)
      (
        label: l10n.browseFilterCreatedChip(
          createdFilterLabel(l10n, c, DateTime.now()),
        ),
        onRemove: () => onChange(f.copyWith(clearCreated: true)),
      ),
    for (final MapEntry(key: uid, value: picked) in f.categories.entries)
      if (picked.isNotEmpty)
        (
          label: picked.join(', '),
          onRemove: () =>
              onChange(f.copyWith(categories: {...f.categories}..remove(uid))),
        ),
    if (f.tags.isNotEmpty)
      (
        label: f.tags.join(', '),
        onRemove: () => onChange(f.copyWith(tags: {})),
      ),
  ];
}

String _surname(String composer) => composer.trim().split(' ').last;
