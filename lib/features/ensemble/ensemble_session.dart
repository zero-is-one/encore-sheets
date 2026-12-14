import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/device_name.dart';
import '../../core/library/library.dart';
import '../../core/models/score.dart';
import '../../core/net/lan_beacon.dart';
import '../share/score_package.dart';
import 'ensemble_peer.dart';
import 'ensemble_protocol.dart';

export 'ensemble_protocol.dart' show EnsembleState, RemoteCommand;

part 'ensemble_follow.dart';

enum EnsembleRole { none, lead, follow }

/// Playing together on one network: one device leads, the others follow
/// its page turns and score changes. The leader listens on a TCP port and
/// answers a UDP broadcast that names its 4-letter code; followers send
/// that broadcast to find it. Messages: [EnsembleMsg].
///
/// A leader can be a reader (its turns lead) or the remote control
/// ([remote]: arrows, a page number, the scores every follower has, and
/// a follower's screen to watch). A follower can show the other half of
/// the leader's spread, drawn by the leader ([spread], [mirror]).
class Ensemble extends ChangeNotifier {
  Ensemble._();

  /// A second session in one process: a leader and a follower in a test.
  @visibleForTesting
  factory Ensemble.separate() => Ensemble._();

  static final shared = Ensemble._();

  static const discoveryPort = 47321;

  /// Around the whole app, so a watched follower can send its screen.
  static final screenKey = GlobalKey();

  EnsembleRole role = EnsembleRole.none;
  String? code;

  /// Leading from the remote control: the reader on this device doesn't
  /// lead while it's open.
  bool remote = false;

  /// Followers (leading), each said hello; the leader's address
  /// (following) is [leaderName].
  List<EnsemblePeer> get peers => [
    for (final p in _followers)
      if (p.greeted) p,
  ];
  String? leaderName;

  /// Leading from a reader with a follower showing the facing page: turns
  /// go two pages at a time.
  bool get leadsSpread =>
      role == EnsembleRole.lead && !remote && peers.any((p) => p.status.spread);

  /// Following: what this device takes from the leader, its page turns
  /// and its score changes. Either can be off (both off: only connected,
  /// for a spread or the remote's commands).
  bool followsPages = true;
  bool followsScores = true;

  /// Two-device spread: this tablet shows the right-hand page of the
  /// leader's spread (or the left), as the leader draws it ([mirror]).
  bool spread = false;
  bool rightPage = true;

  /// The last state shared or heard.
  EnsembleState? state;

  /// Following: called when the leader moves, and on a remote command (set
  /// by the reader).
  ValueChanged<EnsembleState>? onLeaderMoved;
  void Function(RemoteCommand c, int? page)? onCommand;

  /// Leading from a reader: a spread follower turned or tapped its page
  /// (set by the reader), a follower asked for a copy, and how the reader
  /// draws a page for a spread follower.
  ValueChanged<int>? onFollowerTurn;
  void Function(int page, Offset at)? onFollowerTap;
  void Function(String device, String title)? onCopyWanted;
  Future<MirrorFrame?> Function(int page)? drawPage;

  /// Following in a spread: the leader's drawing of this device's page
  /// (null until it comes, or past the score's ends).
  MirrorFrame? mirror;

  PeerStatus? _lastStatus;
  Timer? _frames;
  bool _capturing = false;

  ServerSocket? _server;
  LanBeacon? _beacon;
  final List<EnsemblePeer> _followers = [];
  EnsembleLink? _leader;

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  void _notify() => notifyListeners();

  static String _newCode() {
    const letters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return [for (var i = 0; i < 4; i++) letters[r.nextInt(letters.length)]]
        .join();
  }

  /// Starts leading under a new code; from the remote control with
  /// [asRemote].
  Future<void> lead({bool asRemote = false}) async {
    await leave();
    final c = _newCode();
    _server = await ServerSocket.bind(InternetAddress.anyIPv4, 0);
    _server!.listen(_accept);
    _beacon = await LanBeacon.answer(
      port: discoveryPort,
      prefix: 'ENCORE',
      code: c,
      payload: '${_server!.port}',
    );
    code = c;
    role = EnsembleRole.lead;
    remote = asRemote;
    notifyListeners();
  }

  void _accept(Socket s) {
    late final EnsemblePeer peer;
    peer = EnsemblePeer(
      EnsembleLink(
        s,
        onMessage: (m) => _heardFollower(peer, m),
        onClosed: () => _dropFollower(peer),
      ),
    );
    _followers.add(peer);
  }

  void _heardFollower(EnsemblePeer p, Map<Object?, Object?> m) {
    switch (m['t']) {
      case EnsembleMsg.hello:
        p
          ..greeted = true
          ..status = PeerStatus(name: m['name'] as String? ?? 'Device');
        p.link.send({'t': EnsembleMsg.welcome, 'name': DeviceName.current});
        if (state case final st?) p.link.send(stateToJson(st));
      case EnsembleMsg.status:
        final wasSpread = p.status.spread;
        p.status = PeerStatus.fromJson(p.name, m);
        if (p.status.spread && !wasSpread) p.mirrored = null;
        if (p.status.spread) unawaited(_mirrorTo(p));
      case EnsembleMsg.library:
        p.library = [
          for (final x in (m['scores'] as List?) ?? const [])
            if (x is Map) LibraryEntry.fromJson(x),
        ];
      case EnsembleMsg.need:
        p.wants = (
          uid: m['uid'] as String? ?? '',
          title: m['title'] as String? ?? '',
        );
        onCopyWanted?.call(p.name, p.wants!.title);
      case EnsembleMsg.frame:
        if (!p.watched) return;
        p.frame = base64Decode(m['png'] as String? ?? '');
      case EnsembleMsg.turn:
        onFollowerTurn?.call((m['dir'] as num?)?.toInt() ?? 1);
        return;
      case EnsembleMsg.tap:
        onFollowerTap?.call(
          (m['page'] as num?)?.toInt() ?? 0,
          Offset(
            (m['x'] as num?)?.toDouble() ?? 0,
            (m['y'] as num?)?.toDouble() ?? 0,
          ),
        );
        return;
      default:
        return;
    }
    notifyListeners();
  }

  void _dropFollower(EnsemblePeer p) {
    if (!_followers.remove(p)) return;
    p.link.close();
    notifyListeners();
  }

  /// Leading from a reader: tells the followers the score and page now
  /// showing, and draws the other half of the spread for spread
  /// followers.
  void publish(EnsembleState st) {
    if (role != EnsembleRole.lead || remote) return;
    if (state == st) return;
    _share(st);
  }

  void _share(EnsembleState st) {
    state = st;
    for (final p in [..._followers]) {
      if (!p.link.send(stateToJson(st))) _dropFollower(p);
    }
    for (final p in peers) {
      if (p.status.spread) unawaited(_mirrorTo(p));
    }
  }

  /// The reader's ink or marks changed on the pages spread followers
  /// show: draws them again.
  void redrawMirrors() {
    for (final p in peers) {
      p.mirrored = null;
      if (p.status.spread) unawaited(_mirrorTo(p));
    }
  }

  Future<void> _mirrorTo(EnsemblePeer p) async {
    final st = state;
    final draw = drawPage;
    if (st == null || draw == null || remote) return;
    final page = st.page + (p.status.right ? 1 : -1);
    final key = (uid: st.uid, page: page);
    if (p.mirrored == key) return;
    p.mirrored = key;
    // Past the score's ends the reader may draw a setlist's neighbouring
    // piece there, or nothing.
    final frame = await draw(page);
    // Moved on while drawing: the next one is on its way.
    if (state != st || !_followers.contains(p)) return;
    p.link.send(
      frame?.toJson() ?? {'t': EnsembleMsg.mirror, 'page': page, 'png': ''},
    );
  }

  /// Remote control: a command for every follower.
  void command(RemoteCommand c, {int? page}) {
    if (role != EnsembleRole.lead) return;
    for (final p in peers) {
      p.link.send({'t': EnsembleMsg.command, 'c': c.name, 'page': ?page});
    }
  }

  /// Remote control: every follower opens [e] (on its first page).
  void openScore(LibraryEntry e) {
    if (role != EnsembleRole.lead) return;
    _share((title: e.title, uid: e.uid, page: 0));
    notifyListeners();
  }

  /// Remote control: asks every follower for its library again.
  void askLibraries() {
    for (final p in peers) {
      p.library = null;
      p.link.send({'t': EnsembleMsg.libraryQuery});
    }
    notifyListeners();
  }

  /// The scores every follower has, once they've all answered; null while
  /// some haven't.
  List<LibraryEntry>? get sharedLibrary {
    final ps = peers;
    if (ps.any((p) => p.library == null)) return null;
    return sharedEntries([for (final p in ps) p.library!]);
  }

  /// Starts or stops [p] sending its screen.
  void watch(EnsemblePeer p, {required bool on}) {
    p
      ..watched = on
      ..frame = on ? p.frame : null;
    p.link.send({'t': EnsembleMsg.watch, 'on': on});
    notifyListeners();
  }

  /// Sends [p] the score it asked for, with its ink and marks.
  Future<bool> sendCopy(EnsemblePeer p) async {
    final want = p.wants;
    if (want == null || p.sending) return false;
    final s = _scoreFor(want.uid, want.title);
    if (s == null) return false;
    p.sending = true;
    notifyListeners();
    try {
      final bytes = await scorePackage(s);
      return p.link.send({
        't': EnsembleMsg.copy,
        'uid': s.uid,
        'title': s.title,
        'data': base64Encode(bytes),
      });
    } finally {
      p
        ..sending = false
        ..wants = null;
      notifyListeners();
    }
  }

  /// This library's copy of a score another device names.
  static Score? _scoreFor(String uid, String title) => Library.shared.scores
      .where((s) => sameScore(s.uid, s.title, uid, title))
      .firstOrNull;

  /// Ends leading or following.
  Future<void> leave() async {
    for (final p in _followers) {
      p.link.close();
    }
    _followers.clear();
    await _server?.close();
    _server = null;
    _beacon?.close();
    _beacon = null;
    _leader?.close();
    _leader = null;
    _stopFrames();
    role = EnsembleRole.none;
    remote = false;
    code = null;
    leaderName = null;
    state = null;
    mirror = null;
    notifyListeners();
  }
}
