import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import '../../../core/values/value_vocab.dart';
import '../import_options.dart';
import 'import_values_field.dart';

/// The Import Settings fields for what the new scores join: setlists,
/// libraries (when there are several), and the score fields that group
/// scores (composers, genres, tags, key), each suggesting the
/// values [library] already uses, and on a touchscreen the ones other
/// scores by the picked composers share. Changes come back through [onChanged].
List<Widget> importGroupFields(
  AppLocalizations l10n,
  Library library,
  ImportGroups g,
  ValueChanged<ImportGroups> onChanged,
) {
  final setlists = library.visibleSetlists;
  final libraries = library.libraries;
  final scores = library.scores.where((s) => !s.isItem);

  /// A score list field, suggesting what the library uses and (on a
  /// touchscreen) what other scores by the picked composers share.
  Widget field(
    ValueKind kind,
    IconData icon,
    String label,
    List<String> values,
    ValueChanged<List<String>> set,
  ) {
    final vocab = valueVocab(scores, kind.of);
    return ImportValuesField(
      icon: icon,
      label: label,
      values: values,
      vocab: vocab,
      recentKey: kind.name,
      splitCommas: kind.commaJoined,
      hints: valueHints(
        kind: kind,
        vocab: vocab,
        scores: scores,
        composers: g.composers,
        picked: values,
      ),
      onChanged: set,
    );
  }

  String setlistName(String id) =>
      setlists.where((l) => l.id == id).firstOrNull?.name ?? '';
  String libraryName(String uid) =>
      libraries.where((l) => l.uid == uid).firstOrNull?.name ?? '';
  return [
    // A name no setlist has makes a new setlist for the scores.
    ImportValuesField(
      icon: TablerIcons.playlist,
      label: l10n.importOptionsSetlists,
      values: [
        for (final id in g.setlists)
          if (setlistName(id).isNotEmpty) setlistName(id),
        ...g.newSetlists,
      ],
      vocab: {for (final l in setlists) l.name: l.scoreIds.length},
      onChanged: (names) {
        final all = [for (final l in setlists) (l.id, l.name)];
        final ids = _picked(names, all, g.setlists);
        onChanged(
          g.copyWith(
            setlists: [for (final n in names) ?ids[n]],
            newSetlists: [
              for (final n in names)
                if (ids[n] == null) n,
            ],
          ),
        );
      },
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
        vocab: {for (final l in libraries) l.name: 0},
        onChanged: (names) {
          final all = [for (final l in libraries) (l.uid, l.name)];
          final ids = _picked(names, all, g.libraries);
          onChanged(g.copyWith(libraries: [for (final n in names) ?ids[n]]));
        },
      ),
    field(
      ValueKind.composers,
      TablerIcons.feather,
      l10n.detailsFieldComposers,
      g.composers,
      (v) => onChanged(g.copyWith(composers: v)),
    ),
    field(
      ValueKind.genres,
      TablerIcons.masks_theater,
      l10n.detailsFieldGenres,
      g.genres,
      (v) => onChanged(g.copyWith(genres: v)),
    ),
    field(
      ValueKind.tags,
      TablerIcons.tags,
      l10n.detailsFieldTags,
      g.tags,
      (v) => onChanged(g.copyWith(tags: v)),
    ),
    ImportValuesField(
      icon: TablerIcons.music,
      label: l10n.detailsFieldKey,
      single: true,
      values: [if (g.key.isNotEmpty) g.key],
      vocab: valueVocab(scores, (s) => [s.keySignature]),
      onChanged: (v) => onChanged(g.copyWith(key: v.firstOrNull ?? '')),
    ),
  ];
}

/// Which of [all] (ids and names) each of [names] is: the one already
/// among the [picked] ids where several share its name, else the first.
Map<String, String> _picked(
  List<String> names,
  List<(String, String)> all,
  List<String> picked,
) => {
  for (final n in names)
    if (all.where((e) => e.$2 == n).toList() case final same
        when same.isNotEmpty)
      n: (same.where((e) => picked.contains(e.$1)).firstOrNull ?? same.first)
          .$1,
};
