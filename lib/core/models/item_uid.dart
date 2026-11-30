import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'score.dart';
import 'setlist.dart';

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

/// The uid given to a score saved before uids existed. It's worked out
/// from what the old whole-library sync copied between devices (the local
/// id and date added, or the title when there's no date), so two devices
/// that synced that way give the same score the same uid and don't
/// duplicate it.
String legacyScoreUid(Score s) =>
    'legacy-s-${_hash('${s.id}|${s.addedAt?.toIso8601String() ?? s.title}')}';

/// The uid given to a setlist saved before uids existed (from its id,
/// which the old sync copied between devices).
String legacySetlistUid(Setlist l) => 'legacy-l-${_hash(l.id)}';

/// The bundled test score has the same uid on every device, so first-run
/// libraries merge instead of doubling it.
const bundledScoreUid = 'bundled-test-score';

/// The first 16 hex digits of [text]'s SHA-1.
String _hash(String text) =>
    sha1.convert(utf8.encode(text)).toString().substring(0, 16);
