import 'dart:convert';

import 'package:crypto/crypto.dart';

/// [value] with every map's keys sorted, so equal content encodes alike.
Object? canonical(Object? value) => switch (value) {
  final Map<Object?, Object?> m => {
    for (final k in m.keys.map((k) => '$k').toList()..sort())
      k: canonical(m[k]),
  },
  final List<Object?> l => [for (final x in l) canonical(x)],
  _ => value,
};

/// A short fingerprint of [value]'s content, the same on every device for
/// equal content whatever the key order.
String contentKey(Object? value) =>
    sha1.convert(utf8.encode(jsonEncode(canonical(value)))).toString();

/// The start of fingerprint [key]: enough to tell versions of one thing
/// apart, and small enough to remember for every page of a library.
String shortKey(String key) => key.length > 12 ? key.substring(0, 12) : key;
