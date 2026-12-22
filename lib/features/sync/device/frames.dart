import 'dart:async';
import 'dart:typed_data';

/// What a frame carries.
abstract final class FrameType {
  /// A JSON message (UTF-8).
  static const json = 1;

  /// A JSON message, gzipped (large ones: libraries, plans).
  static const gzJson = 2;

  /// A piece of a file: a u32 transfer id, then the bytes.
  static const chunk = 3;

  /// Nothing: keeps a quiet connection open.
  static const keepAlive = 4;
}

/// One frame: a u32 [type], then a u32 length and that many bytes.
class Frame {
  const Frame(this.type, this.payload);

  final int type;
  final Uint8List payload;

  /// The frame as sent.
  Uint8List encode() {
    final out = Uint8List(8 + payload.length);
    ByteData.sublistView(out)
      ..setUint32(0, type)
      ..setUint32(4, payload.length);
    out.setRange(8, out.length, payload);
    return out;
  }
}

/// The largest frame accepted (a gzipped library of a very large
/// collection still fits).
const maxFrame = 256 * 1024 * 1024;

/// Splits a byte stream into [Frame]s.
class FrameReader extends StreamTransformerBase<List<int>, Frame> {
  const FrameReader();

  @override
  Stream<Frame> bind(Stream<List<int>> stream) {
    final out = StreamController<Frame>();
    final buf = BytesBuilder(copy: false);
    // How much must be here before there's more to read: joining the pieces
    // of a large frame at each one would copy it over and over.
    var need = 8;
    late StreamSubscription<List<int>> sub;
    out
      ..onListen = () {
        sub = stream.listen(
          (data) {
            buf.add(data);
            if (buf.length < need) return;
            final pending = buf.takeBytes();
            var at = 0;
            need = 8;
            while (pending.length - at >= 8) {
              final view = ByteData.sublistView(pending, at);
              final type = view.getUint32(0);
              final len = view.getUint32(4);
              if (len > maxFrame) {
                out.addError(const FormatException('Frame too large'));
                sub.cancel();
                return;
              }
              if (pending.length - at - 8 < len) {
                need = 8 + len;
                break;
              }
              out.add(
                Frame(
                  type,
                  Uint8List.sublistView(pending, at + 8, at + 8 + len),
                ),
              );
              at += 8 + len;
            }
            buf.add(at == 0 ? pending : pending.sublist(at));
          },
          onError: out.addError,
          onDone: out.close,
        );
      }
      ..onPause = (() => sub.pause())
      ..onResume = (() => sub.resume())
      ..onCancel = (() => sub.cancel());
    return out.stream;
  }
}
