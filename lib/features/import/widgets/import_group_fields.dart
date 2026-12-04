import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../import_options.dart';
import 'import_values_field.dart';

/// The Import Settings fields for what the new scores join: setlists,
/// libraries (when there are several), and the score fields that group
/// scores (composers, genres, tags, labels, key), each suggesting the
/// values [library] already uses. Changes come back through [onChanged].
List<Widget> importGroupFields(
  AppLocalizations l10n,
  Library library,
  ImportGroups g,
  ValueChanged<ImportGroups> onChanged,
) {
  final setlists = library.visibleSetlists;
  final libraries = library.libraries;
  final scores = library.scores.where((s) => !s.isItem);
  List<String> used(Iterable<String> Function(Score) values) {
    final seen = <String, String>{};
    for (final s in scores) {
      for (final v in values(s)) {
        if (v.trim().isNotEmpty) seen.putIfAbsent(v.toLowerCase(), () => v);
      }
    }
    return seen.values.toList();
  }

  String setlistName(String id) =>
      setlists.where((l) => l.id == id).firstOrNull?.name ?? '';
  String libraryName(String uid) =>
      libraries.where((l) => l.uid == uid).firstOrNull?.name ?? '';
  return [
    if (setlists.isNotEmpty)
      ImportValuesField(
        icon: TablerIcons.playlist,
        label: l10n.importOptionsSetlists,
        onlySuggestions: true,
        values: [
          for (final id in g.setlists)
            if (setlistName(id).isNotEmpty) setlistName(id),
        ],
        suggestions: [for (final l in setlists) l.name],
        onChanged: (names) => onChanged(
          g.copyWith(
            setlists: [
              for (final n in names)
                ?setlists.where((l) => l.name == n).firstOrNull?.id,
            ],
          ),
        ),
      ),
    if (libraries.length > 1)
      ImportValuesField(
        icon: TablerIcons.books,
        label: l10n.importOptionsLibraries,
        onlySuggestions: true,
        values: [
          for (final uid in g.libraries)
            if (libraryName(uid).isNotEmpty) libraryName(uid),
        ],
        suggestions: [for (final l in libraries) l.name],
        onChanged: (names) => onChanged(
          g.copyWith(
            libraries: [
              for (final n in names)
                ?libraries.where((l) => l.name == n).firstOrNull?.uid,
            ],
          ),
        ),
      ),
    ImportValuesField(
      icon: TablerIcons.feather,
      label: l10n.detailsFieldComposers,
      values: g.composers,
      suggestions: used((s) => s.composers),
      onChanged: (v) => onChanged(g.copyWith(composers: v)),
    ),
    ImportValuesField(
      icon: TablerIcons.masks_theater,
      label: l10n.detailsFieldGenres,
      values: g.genres,
      suggestions: used((s) => s.genres),
      onChanged: (v) => onChanged(g.copyWith(genres: v)),
    ),
    ImportValuesField(
      icon: TablerIcons.tags,
      label: l10n.detailsFieldTags,
      values: g.tags,
      suggestions: used((s) => s.tags),
      onChanged: (v) => onChanged(g.copyWith(tags: v)),
    ),
    ImportValuesField(
      icon: TablerIcons.tag,
      label: l10n.detailsFieldLabels,
      values: g.labels,
      suggestions: used((s) => s.labels),
      onChanged: (v) => onChanged(g.copyWith(labels: v)),
    ),
    ImportValuesField(
      icon: TablerIcons.music,
      label: l10n.detailsFieldKey,
      single: true,
      values: [if (g.key.isNotEmpty) g.key],
      suggestions: used((s) => [s.keySignature]),
      onChanged: (v) => onChanged(g.copyWith(key: v.firstOrNull ?? '')),
    ),
  ];
}
