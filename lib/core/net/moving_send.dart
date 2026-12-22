import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// Sends [request], giving up with a [TimeoutException] only when nothing
/// has moved for [quiet]: each piece of the body that goes out starts the
/// wait again, so a large file on a slow connection isn't cut off.
Future<http.StreamedResponse> sendWhileMoving(
  http.Client client,
  http.BaseRequest request,
  Duration quiet,
) {
  final done = Completer<http.StreamedResponse>();
  Timer? timer;
  void moved() {
    if (done.isCompleted) return;
    timer?.cancel();
    timer = Timer(quiet, () {
      if (done.isCompleted) return;
      done.completeError(TimeoutException('Nothing moved', quiet));
    });
  }

  moved();
  client
      .send(_WatchedRequest(request, moved))
      .then(
        (r) {
          timer?.cancel();
          if (!done.isCompleted) done.complete(r);
        },
        onError: (Object e, StackTrace s) {
          timer?.cancel();
          if (!done.isCompleted) done.completeError(e, s);
        },
      );
  return done.future;
}

/// Nothing more of an answer arrived: a lost connection to whoever handles
/// either of its kinds.
class StalledException extends http.ClientException
    implements TimeoutException {
  StalledException(this.duration, Uri? uri) : super('Nothing moved', uri);

  @override
  final Duration duration;
}

/// [r], its body giving up with a [StalledException] when nothing has arrived
/// for [quiet]: for one that is piped to a file, or read by hand.
http.StreamedResponse whileArriving(http.StreamedResponse r, Duration quiet) =>
    http.StreamedResponse(
      r.stream.timeout(
        quiet,
        onTimeout: (sink) => sink
          ..addError(StalledException(quiet, r.request?.url))
          ..close(),
      ),
      r.statusCode,
      contentLength: r.contentLength,
      request: r.request,
      headers: r.headers,
      isRedirect: r.isRedirect,
      persistentConnection: r.persistentConnection,
      reasonPhrase: r.reasonPhrase,
    );

/// [r] read whole, giving up with a [TimeoutException] only when nothing
/// has arrived for [quiet].
Future<http.Response> readWhileMoving(http.StreamedResponse r, Duration quiet) {
  final done = Completer<http.Response>();
  final bytes = BytesBuilder(copy: false);
  late final StreamSubscription<List<int>> body;
  Timer? timer;
  void moved() {
    timer?.cancel();
    timer = Timer(quiet, () {
      unawaited(body.cancel());
      done.completeError(TimeoutException('Nothing moved', quiet));
    });
  }

  body = r.stream.listen(
    (piece) {
      moved();
      bytes.add(piece);
    },
    onError: (Object e, StackTrace s) {
      timer?.cancel();
      if (!done.isCompleted) done.completeError(e, s);
    },
    onDone: () {
      timer?.cancel();
      if (done.isCompleted) return;
      done.complete(
        http.Response.bytes(
          bytes.takeBytes(),
          r.statusCode,
          request: r.request,
          headers: r.headers,
          isRedirect: r.isRedirect,
          persistentConnection: r.persistentConnection,
          reasonPhrase: r.reasonPhrase,
        ),
      );
    },
    cancelOnError: true,
  );
  moved();
  return done.future;
}

/// GETs [uri] whole, however long it takes while it keeps moving.
Future<http.Response> getWhileMoving(
  http.Client client,
  Uri uri,
  Duration quiet, {
  Map<String, String> headers = const {},
}) async => readWhileMoving(
  await sendWhileMoving(
    client,
    http.Request('GET', uri)..headers.addAll(headers),
    quiet,
  ),
  quiet,
);

/// [inner], saying each time a piece of its body goes out.
class _WatchedRequest extends http.BaseRequest {
  _WatchedRequest(http.BaseRequest inner, this.moved)
    : _body = inner.finalize(),
      super(inner.method, inner.url) {
    headers.addAll(inner.headers);
    contentLength = inner.contentLength;
    followRedirects = inner.followRedirects;
    maxRedirects = inner.maxRedirects;
    persistentConnection = inner.persistentConnection;
  }

  final http.ByteStream _body;
  final void Function() moved;

  static const _piece = 64 * 1024;

  @override
  http.ByteStream finalize() {
    super.finalize();
    return http.ByteStream(
      _body.expand(_split).map((piece) {
        moved();
        return piece;
      }),
    );
  }

  /// [bytes] in pieces small enough to see a slow connection take them.
  static Iterable<List<int>> _split(List<int> bytes) sync* {
    if (bytes.length <= _piece) {
      yield bytes;
      return;
    }
    final all = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
    for (var at = 0; at < all.length; at += _piece) {
      yield Uint8List.sublistView(all, at, math.min(at + _piece, all.length));
    }
  }
}
