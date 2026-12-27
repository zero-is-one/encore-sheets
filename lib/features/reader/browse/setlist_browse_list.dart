import '../../../core/models/setlist_folders.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/values/value_match.dart';
import 'browse_models.dart';
import 'filters/setlist_filters.dart';
import 'setlist_sort.dart';
import 'setlist_tree.dart';

/// How folders and setlists are ordered where [view] shows them as a tree.
NodeOrder setlistNodeOrder(SetlistBrowse view) => view.sort == SetlistSort.mine
    ? byPlace(Library.shared.folderPlaces)
    : byNodeName(ascending: view.sort != SetlistSort.name || view.ascending);

/// The [setlists] (in folders: [tree]) that pass [filters] and whose name or
/// description contains [query], in [view]'s order.
List<Setlist> narrowSetlists(
  List<Setlist> setlists, {
  required SetlistFolder tree,
  required SetlistBrowse view,
  required String query,
  required SetlistFilters filters,
}) {
  final q = foldValue(query);
  final now = DateTime.now();
  final all = view.sort == SetlistSort.mine
      ? setlistsIn(setlistTreeRows(tree, setlistNodeOrder(view)))
      : setlists;
  return sortSetlists(
    [
      for (final l in all)
        if (filters.matches(l, now: now) &&
            (q.isEmpty || foldValue('${l.name} ${l.meta}').contains(q)))
          l,
    ],
    sort: view.sort,
    ascending: view.ascending,
  );
}
