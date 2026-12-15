import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/models/setlist.dart';
import '../score_sections.dart';
import 'created_filter_section.dart';
import 'filter_choices.dart';
import 'filter_header_controls.dart';
import 'pages_filter_section.dart';
import 'score_filter_drawer.dart';
import 'score_filters.dart';
import 'setlist_filters.dart';

String setlistPlayedLabel(AppLocalizations l10n, SetlistPlayed p) =>
    switch (p) {
      SetlistPlayed.thisWeek => l10n.setlistFilterThisWeek,
      SetlistPlayed.thisMonth => l10n.setlistFilterThisMonth,
      SetlistPlayed.never => l10n.setlistFilterNeverPlayed,
    };

String _folderLabel(AppLocalizations l10n, String folder) =>
    folder.isEmpty ? l10n.setlistFilterNoFolder : folder;

/// The Setlists Filters panel's sections, offering the folders found in
/// [setlists] (all of them).
List<Widget> setlistFilterSections({
  required AppLocalizations l10n,
  required List<Setlist> setlists,
  required SetlistFilters filters,
  required ValueChanged<SetlistFilters> onChange,
}) {
  final f = filters;
  final folders =
      {for (final l in setlists) ...SetlistFilters.foldersOf(l)}.toList()
        ..sort((a, b) {
          // "No folder" last.
          if (a.isEmpty != b.isEmpty) return a.isEmpty ? 1 : -1;
          return compareIndexed(a, b);
        });
  final longest = setlists.fold(0, (m, l) => l.pages > m ? l.pages : m);
  return [
    // Only worth offering once setlists are filed in more than one place.
    if (folders.length > 1)
      FilterSection(
        title: l10n.setlistFilterFolder,
        child: FilterChoices(
          options: [for (final d in folders) (d, _folderLabel(l10n, d))],
          selected: f.folders,
          counts: valueCounts(setlists, SetlistFilters.foldersOf),
          onToggle: (d) => onChange(f.copyWith(folders: toggled(f.folders, d))),
        ),
      ),
    FilterSection(
      title: l10n.setlistFilterPlayed,
      child: FilterChoices(
        options: [
          for (final p in SetlistPlayed.values)
            (p, setlistPlayedLabel(l10n, p)),
        ],
        selected: f.played,
        onToggle: (p) => onChange(f.copyWith(played: toggled(f.played, p))),
      ),
    ),
    PagesFilterSection(
      value: f.pages,
      bands: setlistPagesBands,
      longest: longest < 60 ? 60 : longest,
      onChange: (l) => onChange(
        l == null ? f.copyWith(clearPages: true) : f.copyWith(pages: l),
      ),
    ),
    CreatedFilterSection(
      value: f.created,
      added: [for (final l in setlists) l.addedAt],
      onChange: (c) => onChange(
        c == null ? f.copyWith(clearCreated: true) : f.copyWith(created: c),
      ),
    ),
    FilterSection(
      title: l10n.setlistFilterOptions,
      child: FilterChoices(
        options: [
          (#emptySlots, l10n.setlistFilterEmptySlots),
          (#perform, l10n.setlistFilterPerform),
        ],
        selected: {if (f.emptySlots) #emptySlots, if (f.perform) #perform},
        onToggle: (o) => onChange(
          o == #perform
              ? f.copyWith(perform: !f.perform)
              : f.copyWith(emptySlots: !f.emptySlots),
        ),
      ),
    ),
  ];
}

List<ActiveFilter> setlistActiveFilters({
  required AppLocalizations l10n,
  required SetlistFilters filters,
  required ValueChanged<SetlistFilters> onChange,
}) {
  final f = filters;
  return [
    if (f.folders.isNotEmpty)
      (
        label: f.folders.map((d) => _folderLabel(l10n, d)).join(', '),
        onRemove: () => onChange(f.copyWith(folders: {})),
      ),
    if (f.played.isNotEmpty)
      (
        label: [
          for (final p in SetlistPlayed.values)
            if (f.played.contains(p)) setlistPlayedLabel(l10n, p),
        ].join(', '),
        onRemove: () => onChange(f.copyWith(played: {})),
      ),
    if (f.pages case final b?)
      (
        label: pagesFilterLabel(l10n, b),
        onRemove: () => onChange(f.copyWith(clearPages: true)),
      ),
    if (f.created case final c?)
      (
        label: l10n.browseFilterCreatedChip(
          createdFilterLabel(l10n, c, DateTime.now()),
        ),
        onRemove: () => onChange(f.copyWith(clearCreated: true)),
      ),
    if (f.emptySlots)
      (
        label: l10n.setlistFilterEmptySlots,
        onRemove: () => onChange(f.copyWith(emptySlots: false)),
      ),
    if (f.perform)
      (
        label: l10n.setlistFilterPerform,
        onRemove: () => onChange(f.copyWith(perform: false)),
      ),
  ];
}
