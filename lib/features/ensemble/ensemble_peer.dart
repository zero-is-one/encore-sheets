import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'ensemble_protocol.dart';

/// A line-per-message JSON link over [socket]: [send] writes one, and
/// every message heard goes to [onMessage]. [onClosed] runs once, when
/// the other side goes or the link fails.
class EnsembleLink {
  EnsembleLink(
    this.socket, {
    required void Function(Map<Object?, Object?>) onMessage,
    required VoidCallback onClosed,
  }) {
    _sub = socket
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) {
            final Object? m;
            try {
              m = jsonDecode(line);
            } on FormatException {
              return;
            }
            if (m is Map) onMessage(m);
          },
          onDone: () => _closed(onClosed),
          onError: (Object _) => _closed(onClosed),
          cancelOnError: true,
        );
  }

  final Socket socket;
  late final StreamSubscription<String> _sub;
  bool _done = false;

  void _closed(VoidCallback onClosed) {
    if (_done) return;
    _done = true;
    onClosed();
  }

  /// Sends [m]; false if the link has gone.
  bool send(Map<String, Object?> m) {
    if (_done) return false;
    try {
      socket.write('${jsonEncode(m)}\n');
      return true;
    } on Object {
      return false;
    }
  }

  void close() {
    _done = true;
    unawaited(_sub.cancel());
    socket.destroy();
  }
}

/// A follower, as its leader sees it: how it's held and where it is, its
/// library once asked for, its screen while watched, and a copy it asked
/// for.
class EnsemblePeer {
  EnsemblePeer(this.link);

  final EnsembleLink link;
  PeerStatus status = const PeerStatus(name: 'Device');
  String get name => status.name;

  /// Said hello: until then it isn't listed.
  bool greeted = false;

  /// Its library, once it answered `libq`.
  List<LibraryEntry>? library;

  /// Its latest screen while [watched].
  Uint8List? frame;
  bool watched = false;

  /// The score it has no copy of and asked for (uid, title), until sent.
  ({String uid, String title})? wants;

  /// A copy is on its way.
  bool sending = false;

  /// The page last mirrored to it (spread), so each is sent once.
  ({String uid, int page})? mirrored;
}

/// The page a spread follower shows: drawn by the leader with its ink.
class MirrorFrame {
  const MirrorFrame({
    required this.page,
    required this.png,
    required this.aspect,
    this.marks = const [],
  });

  factory MirrorFrame.fromJson(Map<Object?, Object?> m) => MirrorFrame(
    page: (m['page'] as num?)?.toInt() ?? 0,
    png: base64Decode(m['png'] as String? ?? ''),
    aspect: (m['aspect'] as num?)?.toDouble() ?? 0.77,
    marks: [
      for (final x in (m['marks'] as List?) ?? const [])
        if (x is Map) MirrorMark.fromJson(x),
    ],
  );

  /// 0-based page of the leader's score.
  final int page;
  final Uint8List png;

  /// Width over height.
  final double aspect;
  final List<MirrorMark> marks;

  Map<String, Object?> toJson() => {
    't': EnsembleMsg.mirror,
    'page': page,
    'png': base64Encode(png),
    'aspect': aspect,
    'marks': [for (final m in marks) m.toJson()],
  };
}
