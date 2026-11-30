import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// What the leader shares: the score it's on (title and id) and the
/// 0-based page.
typedef EnsembleState = ({String title, int scoreId, int page});

enum EnsembleRole { none, lead, follow }

/// Playing together on one network: one device leads, the others follow
/// its page turns and score changes. The leader listens on a TCP port and
/// answers a UDP broadcast that names its 4-letter code; followers send
/// that broadcast to find it.
class Ensemble extends ChangeNotifier {
  Ensemble._();

  static final shared = Ensemble._();

  static const discoveryPort = 47321;
  static const followModes = ['Page turns', 'Score changes', 'Both'];

  EnsembleRole role = EnsembleRole.none;
  String? code;

  /// Followers' device names (leading), or the leader's (following).
  final List<String> peers = [];

  /// 0 page turns, 1 score changes, 2 both.
  int followMode = 2;

  /// Two-device spread: this tablet shows the right-hand page of the
  /// leader's spread (or the left).
  bool spread = false;
  bool rightPage = true;

  /// The last state shared or heard.
  EnsembleState? state;

  /// Called on a follower when the leader moves (set by the reader).
  ValueChanged<EnsembleState>? onLeaderMoved;

  ServerSocket? _server;
  RawDatagramSocket? _udp;
  final List<Socket> _followers = [];
  Socket? _leader;

  bool get followsPages => followMode != 1;
  bool get followsScores => followMode != 0;

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  static String _newCode() {
    const letters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return [for (var i = 0; i < 4; i++) letters[r.nextInt(letters.length)]]
        .join();
  }

  static String get _deviceName {
    try {
      return Platform.localHostname;
    } on Object {
      return 'Device';
    }
  }

  /// Starts leading under a new code.
  Future<void> lead() async {
    await leave();
    final c = _newCode();
    _server = await ServerSocket.bind(InternetAddress.anyIPv4, 0);
    _server!.listen(_accept);
    _udp = await RawDatagramSocket.bind(
      InternetAddress.anyIPv4,
      discoveryPort,
      reuseAddress: true,
    );
    _udp!.listen((e) {
      if (e != RawSocketEvent.read) return;
      final d = _udp?.receive();
      if (d == null) return;
      if (utf8.decode(d.data, allowMalformed: true) == 'ENCORE?$c') {
        _udp?.send(
          utf8.encode('ENCORE!$c:${_server!.port}'),
          d.address,
          d.port,
        );
      }
    });
    code = c;
    role = EnsembleRole.lead;
    notifyListeners();
  }

  void _accept(Socket s) {
    _followers.add(s);
    s
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) {
            final m = jsonDecode(line) as Map;
            if (m['t'] == 'hello') {
              peers.add(m['name'] as String? ?? 'Device');
              notifyListeners();
              if (state case final st?) _send(s, st);
            }
          },
          onDone: () => _dropFollower(s),
          onError: (Object _) => _dropFollower(s),
        );
  }

  void _dropFollower(Socket s) {
    final i = _followers.indexOf(s);
    if (i < 0) return;
    _followers.removeAt(i);
    if (i < peers.length) peers.removeAt(i);
    notifyListeners();
  }

  /// Joins the session led under [joinCode]: looks for it on the network
  /// for a few seconds. False if no leader answered.
  Future<bool> join(String joinCode) async {
    await leave();
    final c = joinCode.toUpperCase();
    final udp = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0)
      ..broadcastEnabled = true;
    final found = Completer<(InternetAddress, int)?>();
    udp.listen((e) {
      if (e != RawSocketEvent.read) return;
      final d = udp.receive();
      if (d == null) return;
      final msg = utf8.decode(d.data, allowMalformed: true);
      if (msg.startsWith('ENCORE!$c:') && !found.isCompleted) {
        found.complete((d.address, int.parse(msg.split(':').last)));
      }
    });
    for (var i = 0; i < 10 && !found.isCompleted; i++) {
      udp.send(
        utf8.encode('ENCORE?$c'),
        InternetAddress('255.255.255.255'),
        discoveryPort,
      );
      await Future.any([
        found.future,
        Future<void>.delayed(const Duration(milliseconds: 500)),
      ]);
    }
    udp.close();
    if (!found.isCompleted) return false;
    final (address, port) = (await found.future)!;
    // Kept as _leader, and destroyed by leave().
    // ignore: close_sinks
    final s = await Socket.connect(
      address,
      port,
      timeout: const Duration(seconds: 5),
    );
    _leader = s;
    s.write('${jsonEncode({'t': 'hello', 'name': _deviceName})}\n');
    s
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          _heard,
          onDone: _leaderGone,
          onError: (Object _) => _leaderGone(),
        );
    code = c;
    role = EnsembleRole.follow;
    peers
      ..clear()
      ..add(address.address);
    notifyListeners();
    return true;
  }

  void _heard(String line) {
    final m = jsonDecode(line) as Map;
    if (m['t'] != 'state') return;
    final st = (
      title: m['title'] as String? ?? '',
      scoreId: m['id'] as int? ?? 0,
      page: m['page'] as int? ?? 0,
    );
    state = st;
    onLeaderMoved?.call(st);
    notifyListeners();
  }

  void _leaderGone() {
    _leader = null;
    if (role == EnsembleRole.follow) {
      role = EnsembleRole.none;
      code = null;
      peers.clear();
      notifyListeners();
    }
  }

  /// Leading: tells the followers the score and page now showing.
  void publish(EnsembleState st) {
    if (role != EnsembleRole.lead) return;
    if (state == st) return;
    state = st;
    for (final s in [..._followers]) {
      _send(s, st);
    }
  }

  void _send(Socket s, EnsembleState st) {
    try {
      s.write(
        '${jsonEncode({'t': 'state', 'title': st.title, 'id': st.scoreId, 'page': st.page})}\n',
      );
    } on Object {
      _dropFollower(s);
    }
  }

  /// Ends leading or following.
  Future<void> leave() async {
    for (final s in _followers) {
      s.destroy();
    }
    _followers.clear();
    await _server?.close();
    _server = null;
    _udp?.close();
    _udp = null;
    _leader?.destroy();
    _leader = null;
    role = EnsembleRole.none;
    code = null;
    peers.clear();
    state = null;
    notifyListeners();
  }
}
