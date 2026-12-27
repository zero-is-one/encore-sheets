import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/sample_data/sample_library.dart';
import '../../../../core/values/value_merges.dart';
import '../../../../core/values/value_vocab.dart';
import '../../../library/categories/fields_dialog.dart';
import '../browse_models.dart';
import 'score_filters.dart';

/// Opens the Fields window from a Filters panel: on a built-in [field], on
/// the category with uid [category], or with neither on a new category.
typedef EditFields = void Function({ValueKind? field, String? category});

/// [EditFields] for a panel whose filters are [filters] and change with
/// [onChange]: once the window closes, a name picked there that was merged
/// is the one it became. Null in All Libraries, where nothing is edited.
EditFields? editFieldsOf(
  BuildContext context, {
  required ValueGetter<ScoreFilters> filters,
  required ValueChanged<ScoreFilters> onChange,
}) {
  final library = Library.shared.categoriesLibrary?.uid;
  if (library == null) return null;
  return ({field, category}) => unawaited(
    openFields(context, library, field: field, category: category).then((_) {
      if (context.mounted) onChange(filtersAfterMerges(filters(), library));
    }),
  );
}

/// Opens the Fields window for library [uid] on a built-in [field], on the
/// category with uid [category], or with neither on a new category. A name
/// merged there is followed by the filters Scores remembers.
Future<void> openFields(
  BuildContext context,
  String uid, {
  ValueKind? field,
  String? category,
}) async {
  await showFieldsDialog(
    context,
    uid,
    field: field,
    pick: category,
    startNew: field == null && category == null,
  );
  final browse = ScoreBrowse.of(uid);
  browse.filters = filtersAfterMerges(browse.filters, uid);
}

/// [f] with the names no score of library [uid] has any more replaced by
/// what they were merged into, or left out.
ScoreFilters filtersAfterMerges(ScoreFilters f, String uid) {
  Set<String> now(ValueKind kind, Set<String> picked) {
    if (picked.isEmpty) return picked;
    final there = Library.shared.valueScores(uid, kind);
    final merges = [
      for (final m in ValueMerges.shared.of(uid))
        if (m.kind == kind) m,
    ];
    String? follow(String name) {
      var at = name;
      final seen = <String>{};
      while (!there.containsKey(at) && seen.add(at)) {
        at = merges.where((m) => m.from.contains(at)).firstOrNull?.into ?? at;
      }
      return there.containsKey(at) ? at : null;
    }

    return {for (final p in picked) ?follow(p)};
  }

  return f.copyWith(
    composers: now(ValueKind.composers, f.composers),
    genres: now(ValueKind.genres, f.genres),
    tags: now(ValueKind.tags, f.tags),
  );
}
