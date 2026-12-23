import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/device_id.dart';
import '../../core/device_name.dart';
import '../../core/library/library.dart';
import '../../core/models/item_uid.dart';
import '../../core/models/score.dart';
import '../share/score_package.dart';
import 'ensemble_peer.dart';
import 'ensemble_protocol.dart';
import 'net/ensemble_finder.dart';
import 'net/ensemble_invite.dart';
import 'net/ensemble_timing.dart';
import 'net/file_fetch.dart';
import 'shared/ensemble_prefs.dart';
import 'shared/outgoing.dart';
import 'shared/pdf_key.dart';
import 'shared/shared_scores.dart';

export 'ensemble_protocol.dart' show EnsembleState, RemoteCommand;
export 'net/ensemble_invite.dart' show EnsembleInvite;
export 'shared/ensemble_prefs.dart';

part 'ensemble_beat.dart';
part 'ensemble_follow.dart';
part 'ensemble_frames.dart';
part 'ensemble_lead.dart';
part 'ensemble_match.dart';
part 'ensemble_receive.dart';
part 'ensemble_share.dart';

enum EnsembleRole { none, lead, follow }

/// Following: how the connection to the leader is.
enum EnsembleConnection {
  connected,

  /// It dropped a moment ago, and this device is getting back in.
  reconnecting,

  /// Still trying, but long enough that the player should know to turn
  /// pages by hand.
  lost,
}

/// How joining went.
enum EnsembleJoin {
  joined,

  /// No leader answered the code.
  notFound,

  /// The leader answered, but one of the two needs a newer version of the
  /// app.
  update,
}

/// Playing together on one network: one device leads, the others follow
/// its page turns and score changes. The leader listens on a TCP port and
/// announces itself ([EnsembleFinder]); followers find it by its 4-letter
/// code, or go straight to the addresses in its QR code ([EnsembleInvite]).
/// Messages: [EnsembleMsg].
///
/// Both sides say they're there every couple of seconds, so a connection
/// that died quietly is noticed (`ensemble_beat.dart`). A follower then
/// comes back by itself, and the leader goes on listing it; only Leave or
/// End session ends it.
///
/// A leader can be a reader (its turns lead) or the remote control
/// ([remote]: arrows, a page number, the scores every follower has, and
/// a follower's screen to watch). A follower can show the other half of
/// the leader's spread, drawn by the leader ([spread], [mirror]).
class Ensemble extends ChangeNotifier {
  Ensemble._({
    this.timing = const EnsembleTiming(),
    this.finder = const EnsembleFinder(),
    this._deviceId,
    SharedScores? store,
  }) : store = store ?? SharedScores.shared;

  /// A second session in one process: a leader and a follower in a test.
  /// Each is a device of its own, unless given the same [deviceId].
  @visibleForTesting
  factory Ensemble.separate({
    EnsembleTiming timing = const EnsembleTiming(),
    EnsembleFinder finder = const EnsembleFinder(bonjour: false),
    String? deviceId,
    SharedScores? store,
  }) => Ensemble._(
    timing: timing,
    finder: finder,
    deviceId: deviceId ?? newUid(),
    store: store,
  );

  static final shared = Ensemble._();

  final EnsembleTiming timing;
  final EnsembleFinder finder;

  /// The scores leaders shared with this device.
  final SharedScores store;

  /// What was chosen last time.
  late final prefs = EnsemblePrefs.load();

  final String? _deviceId;
  String get _myId => _deviceId ?? DeviceId.current;

  /// Around the whole app, so a watched follower can send its screen.
  static final screenKey = GlobalKey();

  EnsembleRole role = EnsembleRole.none;
  String? code;

  /// Leading from the remote control: the reader on this device doesn't
  /// lead while it's open.
  bool remote = false;

  /// The remote's score list is open: whoever joins is asked for its
  /// library too.
  bool _listing = false;

  /// Leading: the TCP port followers connect to.
  int? get port => _server?.port;

  /// Followers (leading), each said hello, those reconnecting too; the
  /// leader's address (following) is [leaderName].
  List<EnsemblePeer> get peers => [
    for (final p in _followers)
      if (p.greeted) p,
  ];

  /// The followers reachable now.
  List<EnsemblePeer> get connectedPeers => [
    for (final p in _followers)
      if (p.greeted && p.connected) p,
  ];
  String? leaderName;

  /// Following: the [EnsembleVersion] the leader speaks.
  int leaderVersion = EnsembleVersion.current;

  /// Following: how the connection to the leader is.
  EnsembleConnection connection = EnsembleConnection.connected;

  /// Following, and the leader can't be reached now.
  bool get away =>
      role == EnsembleRole.follow && connection != EnsembleConnection.connected;

  /// Leading from a reader with a follower showing the facing page: turns
  /// go two pages at a time.
  bool get leadsSpread =>
      role == EnsembleRole.lead &&
      !remote &&
      connectedPeers.any((p) => p.status.spread);

  /// Where the pages spread followers show are from the leader's: 1 after
  /// it (on the right), -1 before it.
  Set<int> get spreadSides => {
    for (final p in connectedPeers)
      if (p.status.spread) p.status.right ? 1 : -1,
  };

  /// Following: what this device takes from the leader, its page turns
  /// and its score changes. Either can be off (both off: only connected,
  /// for a spread or the remote's commands).
  bool followsPages = true;
  bool followsScores = true;

  /// Two-device spread: this tablet shows the right-hand page of the
  /// leader's spread (or the left), as the leader draws it ([mirror]).
  bool spread = false;
  bool rightPage = true;

  /// The other page was put away because the leader couldn't be reached:
  /// this tablet shows the score itself until it's back.
  bool spreadPaused = false;

  /// The last state shared or heard.
  EnsembleState? state;

  /// Following: called when the leader moves, and on a remote command (set
  /// by the reader).
  ValueChanged<EnsembleState>? onLeaderMoved;
  void Function(RemoteCommand c, int? page)? onCommand;

  /// Leading from a reader: a spread follower turned or tapped its page
  /// (set by the reader; a turn may name the link action pressed there), a
  /// follower asked for a copy, and how the reader draws a page for a
  /// spread follower.
  void Function(int dir, String? action)? onFollowerTurn;
  void Function(int page, Offset at)? onFollowerTap;
  void Function(String device, String title)? onCopyWanted;
  Future<MirrorFrame?> Function(int page)? drawPage;

  /// Following in a spread: the leader's drawing of this device's page
  /// (null until it comes, or past the score's ends).
  MirrorFrame? mirror;

  /// Following: the leader ended a session that shared nothing, so there's
  /// nothing to decide, only to know (set by the reader).
  ValueChanged<String>? onEnded;

  /// This session's id, what everyone reads in it, whether the leader's ink
  /// goes along (leading) and whether players may keep the scores: the
  /// leader's choices, sent to every follower.
  String? sessionId;
  EnsembleReads reads = EnsembleReads.own;
  bool sendsMarkings = true;
  bool mayKeep = false;

  // Leading: what's being played (the current score first, with what it
  // was told by), which PDF each is, and what's ready to send.
  List<Score> _playing = const [];
  List<(String, DocumentVersion)> _playingAs = const [];
  (int, DocumentVersion)? _keyed;
  final Map<String, String> _keys = {};
  final Map<String, ({DocumentVersion version, OutgoingScore score})>
  _outgoing = {};
  final Set<String> _unreadable = {};
  bool _preparing = false;
  int _sendingFiles = 0;

  /// How many scores the remote control has opened: this device's count
  /// when it's the remote, else the last one heard.
  int _opened = 0;

  /// Following: the leader is the remote control.
  bool leaderRemote = false;

  /// Following: this device has been on the score the leader opened last. A
  /// remote control's state goes on saying its first page, so from then on
  /// that isn't where to start (set by the reader).
  bool beenOnLeaders = false;

  /// Following: this device's storage is too full for the leader's scores.
  bool noSpace = false;

  // Following: the leader's PDF, the scores it sends, what's known of their
  // files, those asked for one by one and those that can't be had.
  String _token = '';
  String _leaderPdf = '';
  List<({String uid, String title})> _offered = const [];
  final Map<String, IncomingScore> _items = {};
  final Set<String> _asked = {};
  final Set<String> _hopeless = {};
  final Map<String, int> _damaged = {};
  ({String uid, FileFetch? fetch})? _fetching;
  bool _stoppedForOther = false;

  /// Following: a copy was asked for and hasn't come yet.
  bool _copyAsked = false;

  /// Following: which PDF each of this library's scores is, once read.
  final Map<(int, DocumentVersion), String> _myKeys = {};
  final Set<(int, DocumentVersion)> _reading = {};

  PeerStatus? _lastStatus;
  Timer? _frames;
  bool _capturing = false;

  Timer? _beats;
  DateTime _lastBeat = DateTime.now();

  ServerSocket? _server;
  Future<void> Function()? _stopAnnouncing;
  final List<EnsemblePeer> _followers = [];
  _Farewell? _farewell;

  EnsembleLink? _leader;
  _Way? _way;

  /// Goes up with each session joined or left, so work begun for an
  /// earlier one stops.
  int _generation = 0;

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  void _notify() => notifyListeners();

  /// This library's copy of a score another device names: the one with its
  /// uid, or else one with its title.
  static Score? _scoreFor(String uid, String title) =>
      _scoreWith(uid) ??
      Library.shared.scores
          .where((s) => sameScore(s.uid, s.title, uid, title))
          .firstOrNull;

  static Score? _scoreWith(String uid) => uid.isEmpty
      ? null
      : Library.shared.scores.where((s) => s.uid == uid).firstOrNull;

  /// Ends leading or following, telling the other side it's on purpose.
  Future<void> leave() => _stop(left: true);

  /// [left]: by choice, not because the leader ended it.
  Future<void> _stop({required bool left}) async {
    final was = role;
    final session = sessionId;
    _generation++;
    _beats?.cancel();
    _beats = null;
    _way?.stop();
    _way = null;
    _stopFrames();
    final goodbyes = <Future<void>>[];
    if (was == EnsembleRole.lead) goodbyes.addAll(_endForAll());
    if (_leader case final l?) {
      _leader = null;
      goodbyes.add(l.finish({'t': EnsembleMsg.bye}, within: timing.goodbye));
    }
    role = EnsembleRole.none;
    connection = EnsembleConnection.connected;
    remote = false;
    _listing = false;
    code = null;
    leaderName = null;
    state = null;
    mirror = null;
    spreadPaused = false;
    _forgetSession();
    if (was == EnsembleRole.follow && session != null) {
      store.end(session, left: left);
    }
    notifyListeners();
    await Future.wait(goodbyes);
  }

  void _forgetSession() {
    _fetching?.fetch?.stop();
    _fetching = null;
    _stoppedForOther = _copyAsked = false;
    sessionId = null;
    reads = EnsembleReads.own;
    leaderRemote = beenOnLeaders = false;
    noSpace = false;
    _playing = const [];
    _playingAs = const [];
    _keyed = null;
    _preparing = false;
    _token = _leaderPdf = '';
    _offered = const [];
    for (final m in [_keys, _outgoing, _items, _damaged]) {
      m.clear();
    }
    for (final s in [_unreadable, _asked, _hopeless]) {
      s.clear();
    }
  }
}
