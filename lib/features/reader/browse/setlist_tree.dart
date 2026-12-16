import '../../../core/models/setlist.dart';
import '../../../core/models/setlist_folders.dart';
import 'score_sections.dart';

/// One row of the Setlists list as a tree: a folder or setlist, [depth]
/// folders in.
typedef SetlistTreeRow = ({SetlistNode node, int depth});

/// How the folders and setlists in one folder are ordered.
typedef NodeOrder = int Function(SetlistNode a, SetlistNode b);

/// Folders first, then A to Z; not [ascending], Z to A (folders still
/// first).
NodeOrder byNodeName({bool ascending = true}) => (a, b) {
  if ((a is SetlistFolder) != (b is SetlistFolder)) {
    return a is SetlistFolder ? -1 : 1;
  }
  final by = compareIndexed(a.name, b.name);
  return ascending ? by : -by;
};

/// "Manual" order: those with a place ([SetlistFolders.places]) by it, then
/// the rest as [byNodeName].
NodeOrder byPlace(Map<String, double> places) {
  final byName = byNodeName();
  return (a, b) {
    final (x, y) = (places[a.key], places[b.key]);
    if (x == null && y == null) return byName(a, b);
    if (x == null || y == null) return x == null ? 1 : -1;
    final by = x.compareTo(y);
    return by != 0 ? by : byName(a, b);
  };
}

/// The rows of [top], each folder's in [order]. Only the folders in [open]
/// show what's in them; null opens every one.
List<SetlistTreeRow> setlistTreeRows(
  SetlistFolder top,
  NodeOrder order, {
  Set<String>? open,
}) {
  final rows = <SetlistTreeRow>[];
  void add(SetlistFolder folder, int depth) {
    for (final n in [...folder.children]..sort(order)) {
      rows.add((node: n, depth: depth));
      if (n is SetlistFolder && (open == null || open.contains(n.path))) {
        add(n, depth + 1);
      }
    }
  }

  add(top, 0);
  return rows;
}

/// The setlists among [rows], in order.
List<Setlist> setlistsIn(List<SetlistTreeRow> rows) => [
  for (final r in rows)
    if (r.node case SetlistLeaf(:final setlist)) setlist,
];

/// Where on a row a dragged one would go.
enum DropEdge { before, into, after }

/// A dragged row over row [row] of the list, at [edge] of it. [row] one
/// past the last is the end of the top level.
typedef TreeDrop = ({int row, DropEdge edge});

/// What dropping does: the dragged row goes into folder [into] ('' for the
/// top level); [order] is the keys then in it, or null to put it last.
typedef TreeMove = ({String into, List<String>? order});

/// The folder [node] is in.
String folderOf(SetlistNode node) => switch (node) {
  SetlistLeaf(:final setlist) => cleanFolder(setlist.folder),
  SetlistFolder(:final path) => folderParent(path),
};

/// Where [dragged] goes at [at], counted in rows from the top of the list
/// (2.5 is the middle of the third row), or null where it can't: on
/// itself, or in a folder of its own. The middle of a folder is into it,
/// its edges before and after it; the lower edge of an open folder is the
/// top of what's in it.
TreeDrop? treeDropAt(
  List<SetlistTreeRow> rows,
  SetlistNode dragged,
  double at,
) {
  if (rows.isEmpty) return null;
  if (at >= rows.length) return (row: rows.length, edge: DropEdge.before);
  final i = at < 0 ? 0 : at.floor();
  final part = at < 0 ? 0.0 : at - i;
  final node = rows[i].node;
  if (node.key == dragged.key) return null;
  if (dragged is SetlistFolder && folderHolds(dragged.path, folderOf(node))) {
    return null;
  }
  if (node is! SetlistFolder) {
    return (row: i, edge: part < 0.5 ? DropEdge.before : DropEdge.after);
  }
  if (part < 0.25) return (row: i, edge: DropEdge.before);
  if (part < 0.75) return (row: i, edge: DropEdge.into);
  final opened = i + 1 < rows.length && rows[i + 1].depth > rows[i].depth;
  return opened
      ? (row: i + 1, edge: DropEdge.before)
      : (row: i, edge: DropEdge.after);
}

/// What dropping [dragged] at [drop] does to [top], whose folders are in
/// [order]; null when it would change nothing.
TreeMove? treeMove(
  SetlistFolder top,
  List<SetlistTreeRow> rows,
  SetlistNode dragged,
  TreeDrop drop,
  NodeOrder order,
) {
  final from = folderOf(dragged);
  final end = drop.row >= rows.length;
  if (!end && drop.edge == DropEdge.into) {
    final into = (rows[drop.row].node as SetlistFolder).path;
    return into == from ? null : (into: into, order: null);
  }
  final into = end ? '' : folderOf(rows[drop.row].node);
  final before = [
    for (final n in [...?top.find(into)?.children]..sort(order)) n.key,
  ];
  final keys = [
    for (final k in before)
      if (k != dragged.key) k,
  ];
  final at = end ? keys.length : keys.indexOf(rows[drop.row].node.key);
  // Beside itself: the top of a folder it's already first in.
  if (at < 0) return null;
  final key = dragged is SetlistFolder
      ? SetlistNode.folderKey(folderIn(into, dragged.name))
      : dragged.key;
  keys.insert(at + (!end && drop.edge == DropEdge.after ? 1 : 0), key);
  if (into == from && _same(keys, before)) return null;
  return (into: into, order: keys);
}

bool _same(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
