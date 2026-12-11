import 'dart:math';

final _random = Random.secure();

/// A new permanent id for a score or setlist: 128 random bits, written
/// like a UUID ("3f2a…-…").
String newUid() {
  final b = [for (var i = 0; i < 16; i++) _random.nextInt(256)];
  b[6] = (b[6] & 0x0f) | 0x40; // version 4
  b[8] = (b[8] & 0x3f) | 0x80;
  final hex = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// The bundled test score has the same uid on every device, so first-run
/// libraries merge instead of doubling it.
const bundledScoreUid = 'bundled-test-score';
