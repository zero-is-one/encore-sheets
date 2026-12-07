import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/models/setlist.dart';
import '../score_sections.dart';
import 'created_filter_section.dart';
import 'filter_choices.dart';
import 'filter_header_controls.dart';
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

/// Setlists run longer than scores, so their Length bands differ.
const setlistLengthBands = [
  LengthBand.upTo30,
  LengthBand.upTo60,
  LengthBand.over60,
];

/// The Setlists Filters panel's sections, offering the folders found in
/// [setlists] (all of them).
List<Widget> setlistFilterSections({
  required AppLocalizations l10n,
  required List<Setlist> setlists,
  required SetlistFilters filters,
  required ValueChanged<SetlistFilters> onChange,
}) {
  final f = filters;
  final folders = {for (final l in setlists) l.folder}.toList()
    ..sort((a, b) {
      // "No folder" last.
      if (a.isEmpty != b.isEmpty) return a.isEmpty ? 1 : -1;
      return compareIndexed(a, b);
    });
  return [
    // Only worth offering once setlists are filed in more than one place.
    if (folders.length > 1)
      FilterSection(
        title: l10n.setlistFilterFolder,
        child: FilterChoices(
          options: [for (final d in folders) (d, _folderLabel(l10n, d))],
          selected: f.folders,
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
    FilterSection(
      title: l10n.browseFilterDuration,
      child: FilterChoices(
        options: [
          for (final b in setlistLengthBands) (b, lengthBandLabel(l10n, b)),
        ],
        selected: {?f.length},
        onToggle: (b) => onChange(
          f.length == b ? f.copyWith(clearLength: true) : f.copyWith(length: b),
        ),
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
    if (f.length case final b?)
      (
        label: lengthBandLabel(l10n, b),
        onRemove: () => onChange(f.copyWith(clearLength: true)),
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
