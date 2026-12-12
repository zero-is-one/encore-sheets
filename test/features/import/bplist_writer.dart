import 'dart:convert';
import 'dart:typed_data';

import 'package:encore_sheets/features/import/other_apps/forscore/bplist.dart';

/// Writes [value] as a binary property list (`bplist00`), for test
/// fixtures. Takes maps with string keys, lists, strings, ints, doubles,
/// bools, null, `Uint8List`, `DateTime` and [PlistUid]. Every value is its
/// own object (no sharing), with 2-byte references and 4-byte offsets.
Uint8List writeBplist(Object? value) {
  final objects = <List<int>>[];

  int add(Object? v) {
    final index = objects.length;
    objects.add(const []);
    objects[index] = _encode(v, add);
    return index;
  }

  add(value);
  final out = BytesBuilder()..add(ascii.encode('bplist00'));
  final offsets = <int>[];
  for (final o in objects) {
    offsets.add(out.length);
    out.add(o);
  }
  final table = out.length;
  for (final o in offsets) {
    out.add(_be(o, 4));
  }
  out
    ..add(List.filled(6, 0))
    ..add([4, 2])
    ..add(_be(objects.length, 8))
    ..add(_be(0, 8))
    ..add(_be(table, 8));
  return out.toBytes();
}

List<int> _be(int v, int size) => [
  for (var i = size - 1; i >= 0; i--) (v >> (8 * i)) & 0xff,
];

List<int> _head(int kind, int count) => count < 15
    ? [kind << 4 | count]
    : [kind << 4 | 0xf, 0x13, ..._be(count, 8)];

List<int> _encode(Object? v, int Function(Object?) add) {
  switch (v) {
    case null:
      return [0x00];
    case final bool b:
      return [b ? 0x09 : 0x08];
    case final int i:
      return [0x13, ..._be(i, 8)];
    case final double d:
      final b = ByteData(8)..setFloat64(0, d);
      return [0x23, ...b.buffer.asUint8List()];
    case final DateTime t:
      final s = t.difference(DateTime.utc(2001)).inMicroseconds / 1e6;
      final b = ByteData(8)..setFloat64(0, s);
      return [0x33, ...b.buffer.asUint8List()];
    case final Uint8List d:
      return [..._head(0x4, d.length), ...d];
    case final PlistUid u:
      return [0x83, ..._be(u.value, 4)];
    case final String s:
      if (s.codeUnits.every((c) => c < 0x80)) {
        return [..._head(0x5, s.length), ...ascii.encode(s)];
      }
      return [
        ..._head(0x6, s.length),
        for (final c in s.codeUnits) ...[c >> 8, c & 0xff],
      ];
    case final List<Object?> l:
      final refs = [for (final x in l) add(x)];
      return [..._head(0xA, l.length), for (final r in refs) ..._be(r, 2)];
    case final Map<Object?, Object?> m:
      final keys = [for (final k in m.keys) add(k)];
      final values = [for (final x in m.values) add(x)];
      return [
        ..._head(0xD, m.length),
        for (final r in keys) ..._be(r, 2),
        for (final r in values) ..._be(r, 2),
      ];
  }
  throw ArgumentError('cannot write ${v.runtimeType}');
}
