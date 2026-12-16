import 'package:flutter/foundation.dart';

import '../../core/models/score.dart';
import 'ensemble_protocol.dart';
import 'net/ensemble_link.dart';
import 'shared/outgoing.dart';

export 'mirror_frame.dart';
export 'net/ensemble_link.dart';

/// A follower, as its leader sees it: how it's held and where it is, its
/// library once asked for, its screen while watched, and a copy it asked
/// for. It outlives its connection: a follower that drops out stays
/// listed (not [connected]) and gets a new [link] when it comes back.
class EnsemblePeer {
  EnsemblePeer(this.link);

  EnsembleLink link;
  PeerStatus status = const PeerStatus(name: 'Device');
  String get name => status.name;

  /// Its permanent device id (empty: an older version, which sends none).
  String id = '';

  /// The [EnsembleVersion] it speaks.
  int version = 1;

  /// Answers pings, so its silence means it's gone.
  bool get beats => version >= 2;

  /// Said hello: until then it isn't listed.
  bool greeted = false;
  final DateTime since = DateTime.now();

  /// Reachable now; else it's reconnecting.
  bool connected = true;

  /// Its library, once it answered `libq`.
  List<LibraryEntry>? library;

  /// Its latest screen while [watched].
  Uint8List? frame;
  bool watched = false;

  /// The score it has no copy of and asked for (uid, title), until sent.
  ({String uid, String title})? wants;

  /// A copy is on its way.
  bool sending = false;

  /// Scores it was given one by one (Send copy, Read leader's), by uid.
  final Map<String, Score> granted = {};

  /// What it has been told of each score sent to it, and the files it may
  /// fetch with [token], by fingerprint.
  final Map<String, OutgoingScore> told = {};
  final Map<String, OutgoingFile> files = {};
  String token = '';

  /// Stops each file on its way to it.
  final Set<VoidCallback> sendingFiles = {};

  /// How many of the [total] scores offered to it are there, and whether it
  /// has no space for more.
  int ready = 0;
  int total = 0;
  bool full = false;
  bool get hasAll => total > 0 && ready >= total;

  /// The page last mirrored to it (spread), so each is sent once.
  ({String uid, int page})? mirrored;
}
