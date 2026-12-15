import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/core/models/setlist_folders.dart';
import 'package:encore_sheets/features/reader/browse/setlist_tree.dart';
import 'package:flutter_test/flutter_test.dart';

Setlist _l(String name, [String folder = '']) => Setlist(
  id: name,
  uid: name,
  name: name,
  meta: '',
  scoreIds: const [],
  folder: folder,
);

void main() {
  final top = setlistTree(
    [_l('a1', 'A'), _l('a2', 'A'), _l('x'), _l('y')],
    kept: ['B'],
  );
  final order = byPlace(const {});

  // 0 A/ · 1 a1 · 2 a2 · 3 B/ · 4 x · 5 y
  final rows = setlistTreeRows(top, order, open: {'A'});
  SetlistNode node(int i) => rows[i].node;

  TreeMove? drop(int dragged, double at) =>
      switch (treeDropAt(rows, node(dragged), at)) {
        final d? => treeMove(top, rows, node(dragged), d, order),
        null => null,
      };

  test('rows follow the open folders', () {
    expect(rows.map((r) => r.node.name), ['A', 'a1', 'a2', 'B', 'x', 'y']);
    expect(rows.map((r) => r.depth), [0, 1, 1, 0, 0, 0]);
  });

  test('the middle of a folder is into it, last', () {
    final move = drop(4, 3.5)!;
    expect(move.into, 'B');
    expect(move.order, isNull);
  });

  test('a folder\'s edges are beside it; an open one\'s lower edge is its '
      'first row', () {
    expect(drop(5, 3.1)!.order, ['f:A', 's:y', 'f:B', 's:x']);
    expect(drop(5, 3.9)!.order, ['f:A', 'f:B', 's:y', 's:x']);
    final first = drop(5, 0.9)!;
    expect(first.into, 'A');
    expect(first.order, ['s:y', 's:a1', 's:a2']);
  });

  test('between setlists, in their folder', () {
    expect(drop(4, 1.8)!.order, ['s:a1', 's:x', 's:a2']);
    final out = drop(1, 4.9)!;
    expect(out.into, '');
    expect(out.order, ['f:A', 'f:B', 's:x', 's:a1', 's:y']);
  });

  test('above the list is its top, below it the end of the top level', () {
    expect(drop(5, -3)!.order!.first, 's:y');
    final out = drop(1, 9)!;
    expect(out.into, '');
    expect(out.order, ['f:A', 'f:B', 's:x', 's:y', 's:a1']);
  });

  test('nothing for where it is, itself, or in its own folder', () {
    expect(drop(4, 5.1), isNull);
    expect(drop(1, 0.5), isNull);
    expect(drop(4, 4.5), isNull);
    expect(drop(0, 1.5), isNull);
  });

  test('a moved folder\'s key is its new path', () {
    expect(drop(3, 1.2)!.order, ['f:A › B', 's:a1', 's:a2']);
  });
}
