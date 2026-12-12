import 'dart:convert';
import 'dart:typed_data';

/// A binary property list (`bplist00`) that can't be read.
class BplistException implements Exception {
  const BplistException(this.message);

  final String message;

  @override
  String toString() => 'BplistException: $message';
}

/// A reference to another object in a keyed archive (`CF$UID`).
class PlistUid {
  const PlistUid(this.value);

  final int value;

  @override
  bool operator ==(Object other) => other is PlistUid && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'PlistUid($value)';
}

/// Reads an Apple binary property list into Dart values: `Map<String,
/// Object?>` (keys that aren't strings are turned into strings), `List`,
/// `String`, `int`, `double`, `bool`, `DateTime` (UTC), `Uint8List`,
/// [PlistUid] and null.
///
/// Written from the published layout: `bplist00`, the objects, an offset
/// table, and a 32-byte trailer giving the sizes and the top object.
Object? readBplist(Uint8List bytes) => _Bplist(bytes).read();

/// Whether [bytes] start like a binary property list.
bool isBplist(List<int> bytes) =>
    bytes.length >= 8 &&
    ascii.decode(bytes.sublist(0, 8), allowInvalid: true) == 'bplist00';

class _Bplist {
  _Bplist(this.bytes) : data = ByteData.sublistView(bytes);

  final Uint8List bytes;
  final ByteData data;
  late final int _offsetSize;
  late final int _refSize;
  late final List<int> _offsets;
  final _busy = <int>{};

  Object? read() {
    if (!isBplist(bytes) || bytes.length < 8 + 32) {
      throw const BplistException('not a binary plist');
    }
    final t = bytes.length - 32;
    _offsetSize = bytes[t + 6];
    _refSize = bytes[t + 7];
    final count = _uint(t + 8, 8);
    final top = _uint(t + 16, 8);
    final table = _uint(t + 24, 8);
    if (_offsetSize < 1 ||
        _offsetSize > 8 ||
        _refSize < 1 ||
        _refSize > 8 ||
        count < 1 ||
        top >= count ||
        table + count * _offsetSize > t) {
      throw const BplistException('bad trailer');
    }
    _offsets = [
      for (var i = 0; i < count; i++)
        _uint(table + i * _offsetSize, _offsetSize),
    ];
    return _object(top);
  }

  int _uint(int at, int size) {
    if (at < 0 || at + size > bytes.length) {
      throw const BplistException('past the end');
    }
    var v = 0;
    for (var i = 0; i < size; i++) {
      v = (v << 8) | bytes[at + i];
    }
    return v;
  }

  Object? _object(int ref) {
    if (ref < 0 || ref >= _offsets.length) {
      throw const BplistException('bad object reference');
    }
    // A container holding itself would never end.
    if (!_busy.add(ref)) throw const BplistException('cycle');
    try {
      return _at(_offsets[ref]);
    } finally {
      _busy.remove(ref);
    }
  }

  /// The count in a marker's low nibble, or the int object after it when
  /// the nibble is 0xF; and where the contents start.
  (int, int) _count(int at) {
    final low = bytes[at] & 0x0f;
    if (low != 0x0f) return (low, at + 1);
    final marker = bytes[at + 1];
    if (marker >> 4 != 0x1) throw const BplistException('bad count');
    final size = 1 << (marker & 0x0f);
    return (_uint(at + 2, size), at + 2 + size);
  }

  List<int> _refs(int at, int n) => [
    for (var i = 0; i < n; i++) _uint(at + i * _refSize, _refSize),
  ];

  Object? _at(int at) {
    if (at >= bytes.length) throw const BplistException('past the end');
    final marker = bytes[at];
    switch (marker >> 4) {
      case 0x0:
        return switch (marker) {
          0x08 => false,
          0x09 => true,
          _ => null,
        };
      case 0x1:
        final size = 1 << (marker & 0x0f);
        if (size == 16) {
          // 128-bit: the value is in the low 8 bytes.
          return data.getInt64(at + 9);
        }
        if (at + 1 + size > bytes.length) {
          throw const BplistException('past the end');
        }
        return switch (size) {
          1 => data.getUint8(at + 1),
          2 => data.getUint16(at + 1),
          4 => data.getUint32(at + 1),
          8 => data.getInt64(at + 1),
          _ => throw const BplistException('bad int'),
        };
      case 0x2:
        return switch (1 << (marker & 0x0f)) {
          4 => data.getFloat32(at + 1),
          8 => data.getFloat64(at + 1),
          _ => throw const BplistException('bad real'),
        };
      case 0x3:
        final seconds = data.getFloat64(at + 1);
        return DateTime.utc(2001)
            .add(Duration(microseconds: (seconds * 1e6).round()));
      case 0x4:
        final (n, start) = _count(at);
        _check(start, n);
        return Uint8List.fromList(bytes.sublist(start, start + n));
      case 0x5:
        final (n, start) = _count(at);
        _check(start, n);
        return latin1.decode(bytes.sublist(start, start + n));
      case 0x6:
        final (n, start) = _count(at);
        _check(start, n * 2);
        return String.fromCharCodes([
          for (var i = 0; i < n; i++) data.getUint16(start + i * 2),
        ]);
      case 0x8:
        return PlistUid(_uint(at + 1, (marker & 0x0f) + 1));
      case 0xA || 0xC:
        final (n, start) = _count(at);
        _check(start, n * _refSize);
        return [for (final r in _refs(start, n)) _object(r)];
      case 0xD:
        final (n, start) = _count(at);
        _check(start, n * 2 * _refSize);
        final keys = _refs(start, n);
        final values = _refs(start + n * _refSize, n);
        return <String, Object?>{
          for (var i = 0; i < n; i++) '${_object(keys[i])}': _object(values[i]),
        };
    }
    throw BplistException('unknown marker 0x${marker.toRadixString(16)}');
  }

  void _check(int start, int length) {
    if (start + length > bytes.length) {
      throw const BplistException('past the end');
    }
  }
}

/// Unpacks an `NSKeyedArchiver` archive (a plist with `$objects` and
/// `$top`) into plain values: references resolved, `NS.keys`/`NS.objects`
/// dictionaries turned into maps, arrays into lists, strings and data as
/// they are. Each other object becomes a map with its class name under
/// `$class`. [root] picks the `$top` entry (usually `root`).
Object? unarchiveKeyed(Object? plist, {String root = 'root'}) {
  if (plist is! Map || plist[r'$objects'] is! List || plist[r'$top'] is! Map) {
    throw const BplistException('not a keyed archive');
  }
  final objects = plist[r'$objects'] as List;
  final top = (plist[r'$top'] as Map)[root];
  final done = <int, Object?>{};
  final busy = <int>{};
  late final Object? Function(Object?) unpack;

  Object? resolve(Object? v) {
    if (v is! PlistUid) return v;
    final i = v.value;
    if (i < 0 || i >= objects.length) return null;
    if (done.containsKey(i)) return done[i];
    if (!busy.add(i)) return null; // a cycle: leave it out
    try {
      return done[i] = unpack(objects[i]);
    } finally {
      busy.remove(i);
    }
  }

  String? className(Object? cls) => switch (resolve(cls)) {
    final Map<Object?, Object?> m => m[r'$classname'] as String?,
    _ => null,
  };

  unpack = (Object? o) {
    if (o == r'$null') return null;
    if (o is! Map) return o;
    final cls = className(o[r'$class']);
    if (o['NS.keys'] case final List<Object?> keys) {
      final values = o['NS.objects'] as List<Object?>? ?? const [];
      return <String, Object?>{
        for (var i = 0; i < keys.length && i < values.length; i++)
          '${resolve(keys[i])}': resolve(values[i]),
      };
    }
    if (o['NS.objects'] case final List<Object?> items) {
      return [for (final x in items) resolve(x)];
    }
    if (o['NS.string'] case final String s) return s;
    if (o['NS.bytes'] case final Uint8List b) return b;
    if (o['NS.data'] case final Uint8List b) return b;
    if (o['NS.time'] case final num t) {
      return DateTime.utc(2001).add(Duration(microseconds: (t * 1e6).round()));
    }
    return <String, Object?>{
      r'$class': cls,
      for (final e in o.entries)
        if (e.key != r'$class') '${e.key}': resolve(e.value),
    };
  };

  return resolve(top);
}
