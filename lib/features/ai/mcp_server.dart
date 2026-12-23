import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../reader/settings/app_prefs.dart';
import 'ai_store.dart';
import 'audio_links.dart';
import 'mcp_http.dart';
import 'mcp_oauth.dart';
import 'mcp_rpc.dart';

/// The MCP server assistants connect to over the local network
/// (Streamable HTTP: JSON-RPC posted to `/mcp`, answered as JSON). Every
/// `/mcp` request needs `Authorization: Bearer <token>`; tokens come from
/// pairing ([McpOAuth]). Runs while the app is in the foreground and
/// [AiStore.enabled] is on, and never while Restrictions lock external
/// connections.
class AiServer extends ChangeNotifier {
  AiServer({this.port = defaultPort});

  static AiServer shared = AiServer();

  static const defaultPort = 47330;

  /// Port to listen on (0: any free port, as in tests).
  final int port;

  HttpServer? _server;
  McpOAuth _oauth = McpOAuth();
  bool _starting = false;
  bool _paused = false;

  /// Meant to be running: a stop while it's still starting wins.
  bool _wanted = false;

  /// Address assistants connect to ("http://192.168.1.20:47330/mcp"),
  /// while running.
  String? address;

  /// Why the server couldn't start (or can't be reached), if so.
  AiServerError? error;

  /// The system's message for [AiServerError.startFailed].
  String errorDetail = '';

  /// Requests answered since it started.
  int requests = 0;

  bool get running => _server != null;
  int? get boundPort => _server?.port;

  /// Locked by Restrictions, and Connect an AI isn't open with the
  /// passcode. Closing it stops the server: an assistant can change what
  /// other tools lock.
  static bool get locked => Restrictions.shared.locksTool(LockedTool.ai);

  /// Fires when the server, the assistants, or the
  /// restrictions change (for the settings page).
  static Listenable get changes =>
      Listenable.merge([shared, AiStore.shared, Restrictions.shared]);

  /// Starts if the user turned it on (at launch and on resume).
  Future<void> startIfEnabled() async {
    if (AiStore.shared.enabled && !locked) await start();
  }

  /// Turns the server on or off and remembers the choice.
  Future<void> setOn(bool on) async {
    if (on && locked) return;
    AiStore.shared.setEnabled(on);
    on ? await start() : await stop();
  }

  /// Whether a system error [code] says the port is taken: on Linux and
  /// Android, Apple's systems, and Windows.
  @visibleForTesting
  static bool portTaken(int? code) => code == 98 || code == 48 || code == 10048;

  Future<void> start() async {
    if (locked) return;
    _wanted = true;
    if (running || _starting) return;
    _starting = true;
    error = null;
    try {
      await _listen();
    } finally {
      _starting = false;
      notifyListeners();
    }
    // Turned off, then on again, before the port was let go of.
    if (_wanted && !running && error == null) await start();
  }

  Future<void> _listen() async {
    try {
      final s = await HttpServer.bind(InternetAddress.anyIPv4, port);
      if (!_wanted || locked) return await s.close(force: true);
      _server = s;
      _oauth = McpOAuth();
      requests = 0;
      s.listen((r) => unawaited(_serve(r)));
      final ip = await lanAddress();
      // Stopped meanwhile.
      if (!identical(_server, s)) return;
      _reachedAt(ip, s.port);
    } on SocketException catch (e) {
      error = portTaken(e.osError?.errorCode)
          ? AiServerError.portInUse
          : AiServerError.startFailed;
      errorDetail = e.message;
    }
  }

  void _reachedAt(String? ip, int port) {
    address = 'http://${ip ?? 'localhost'}:$port/mcp';
    error = ip == null ? AiServerError.noNetwork : null;
  }

  /// Looks up this device's address again: the network may have come up, or
  /// changed, since the server started ([find] stands in for the lookup in
  /// tests).
  Future<void> refreshAddress({
    Future<String?> Function() find = lanAddress,
  }) async {
    final s = _server;
    // Still starting: it looks itself.
    if (s == null || address == null) return;
    final ip = await find();
    if (!identical(_server, s)) return;
    final was = address;
    _reachedAt(ip, s.port);
    if (address != was) notifyListeners();
  }

  Future<void> stop() async {
    _wanted = false;
    final s = _server;
    _server = null;
    address = null;
    notifyListeners();
    await s?.close(force: true);
  }

  /// App went to the background: stop listening until it's back.
  Future<void> pause() async {
    if (!running && !(_starting && _wanted)) return;
    _paused = true;
    await stop();
  }

  Future<void> resume() async {
    if (!_paused) return;
    _paused = false;
    await startIfEnabled();
  }

  /// This device's IPv4 address on the local network, preferring Wi-Fi
  /// and private ranges.
  static Future<String?> lanAddress() async {
    try {
      final all = await NetworkInterface.list(type: InternetAddressType.IPv4);
      int rank(NetworkInterface i, InternetAddress a) {
        final ip = a.address;
        final private =
            ip.startsWith('192.168.') ||
            ip.startsWith('10.') ||
            RegExp(r'^172\.(1[6-9]|2\d|3[01])\.').hasMatch(ip);
        final wifi = RegExp(
          'wlan|wi-?fi|en0',
          caseSensitive: false,
        ).hasMatch(i.name);
        return (private ? 2 : 0) + (wifi ? 1 : 0);
      }

      final found = [
        for (final i in all)
          for (final a in i.addresses)
            if (!a.isLoopback && !a.isLinkLocal) (i, a),
      ]..sort((x, y) => rank(y.$1, y.$2) - rank(x.$1, x.$2));
      return found.firstOrNull?.$2.address;
    } on Object {
      return null;
    }
  }

  Future<void> _serve(HttpRequest req) async {
    try {
      final host = req.headers.host ?? 'localhost';
      final base = 'http://$host:${req.headers.port ?? _server?.port}';
      if (locked) {
        await sendJson(req, 403, {'error': 'Connections are restricted'});
      } else if (await _oauth.handle(req, base)) {
        // Pairing.
      } else if (await AudioLinks.handle(req)) {
        // A recording.
      } else if (req.uri.path == '/mcp') {
        await _mcp(req, base);
      } else {
        await sendJson(req, 404, {'error': 'Not found'});
      }
    } on Object catch (e) {
      debugPrint('MCP request failed: $e');
      try {
        await sendEmpty(req, 500);
      } on Object {
        // Already answered.
      }
    }
    requests++;
    notifyListeners();
  }

  Future<void> _mcp(HttpRequest req, String base) async {
    // Browsers on other sites must not reach the server (DNS rebinding).
    final origin = req.headers.value('origin');
    if (origin != null && Uri.tryParse(origin)?.host != req.requestedUri.host) {
      return sendJson(req, 403, {'error': 'Origin not allowed'});
    }
    final auth = req.headers.value(HttpHeaders.authorizationHeader) ?? '';
    final token = auth.startsWith('Bearer ') ? auth.substring(7).trim() : '';
    final who = AiStore.shared.assistantFor(token);
    if (who == null) {
      return sendJson(
        req,
        401,
        {'error': 'Unauthorized'},
        headers: {
          'WWW-Authenticate':
              'Bearer resource_metadata='
              '"$base/.well-known/oauth-protected-resource"',
        },
      );
    }
    if (req.method != 'POST') {
      // No server-to-client stream: everything is answered inline.
      return sendEmpty(req, 405, headers: {'Allow': 'POST'});
    }
    AiStore.shared.seen(who);
    who.server = base;
    final text = await readBody(req, max: maxCall);
    if (text == null) return sendJson(req, 413, McpRpc.tooLarge());
    Object? message;
    try {
      message = jsonDecode(text);
    } on FormatException {
      return sendJson(req, 400, McpRpc.parseError());
    }
    final reply = await McpRpc.handle(message, who);
    if (reply == null) return sendEmpty(req, 202);
    await sendJson(req, 200, reply);
  }
}

/// Why [AiServer] isn't reachable.
enum AiServerError {
  /// Running, but the device has no local network address.
  noNetwork,

  /// Another app holds [AiServer.port].
  portInUse,

  /// Couldn't listen ([AiServer.errorDetail] says why).
  startFailed,
}
