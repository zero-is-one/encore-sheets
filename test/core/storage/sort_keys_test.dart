import 'package:encore_sheets/core/storage/db/sort_keys.dart';
import 'package:flutter_test/flutter_test.dart';

/// The ids of [keys] in key order.
List<String> _ordered(Map<String, double> keys) =>
    (keys.entries.toList()..sort((a, b) => a.value.compareTo(b.value)))
        .map((e) => e.key)
        .toList();

/// How many ids' keys differ between [a] and [b].
int _changed(Map<String, double> a, Map<String, double> b) =>
    b.entries.where((e) => a[e.key] != e.value).length;

void main() {
  final start = sortKeys<String>(['a', 'b', 'c', 'd', 'e'], const {});

  test('a new list counts up', () {
    expect(start, {'a': 0, 'b': 1, 'c': 2, 'd': 3, 'e': 4});
  });

  test('moving one to the front or the back changes its key only', () {
    final front = sortKeys<String>(['d', 'a', 'b', 'c', 'e'], start);
    expect(_ordered(front), ['d', 'a', 'b', 'c', 'e']);
    expect(_changed(start, front), 1);
    final back = sortKeys<String>(['b', 'c', 'd', 'e', 'a'], start);
    expect(_ordered(back), ['b', 'c', 'd', 'e', 'a']);
    expect(_changed(start, back), 1);
  });

  test('new ids fit between their neighbors', () {
    final keys = sortKeys<String>([
      'x',
      'a',
      'b',
      'y',
      'z',
      'c',
      'd',
      'e',
    ], start);
    expect(_ordered(keys), ['x', 'a', 'b', 'y', 'z', 'c', 'd', 'e']);
    expect(_changed(start, keys), 3);
  });

  test('a reversed list keeps the order asked for', () {
    final keys = sortKeys<String>(['e', 'd', 'c', 'b', 'a'], start);
    expect(_ordered(keys), ['e', 'd', 'c', 'b', 'a']);
  });

  test('renumbers when there is no room left between two keys', () {
    // Each new id goes just after 'a': the gap left halves each time.
    final order = ['a', 'b'];
    var keys = sortKeys<String>(order, const {});
    for (var i = 0; i < 80; i++) {
      order.insert(1, 'n$i');
      keys = sortKeys<String>(order, keys);
    }
    expect(_ordered(keys), order);
  });
}
