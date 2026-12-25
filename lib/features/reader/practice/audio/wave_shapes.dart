import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:just_waveform/just_waveform.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/audio/audio_engine.dart';
import '../../../../core/audio/playable_file.dart';
import 'one_at_a_time.dart';

/// How loud a file is all the way through: [perSecond] values a second,
/// each 0–255 of its loudest.
typedef WaveShape = Uint8List;

/// The pictures of the sound: made once for each file, one file at a time,
/// and kept in the cache folder. Tells its listeners when one is ready.
class WaveShapes extends ChangeNotifier {
  WaveShapes._();

  static final shared = WaveShapes._();
  static const perSecond = 20;

  final _shapes = <String, WaveShape?>{};
  final _turns = OneAtATime();

  /// The shape of the file at [path], [length] long. Null while it's being
  /// made, and for one that can't be read.
  WaveShape? of(String? path, Duration length) {
    if (path == null || !AudioEngine.available || length <= Duration.zero) {
      return null;
    }
    if (_shapes.containsKey(path)) return _shapes[path];
    _shapes[path] = null;
    unawaited(
      _turns.run(() async {
        try {
          _shapes[path] = await _make(path, length);
        } on Object catch (e) {
          debugPrint('Picture of $path: $e');
          // It may still be on its way: tried again the next time.
          if (!File(path).existsSync()) _shapes.remove(path);
          return;
        }
        notifyListeners();
      }),
    );
    return null;
  }

  Future<WaveShape?> _make(String path, Duration length) async {
    final file = File(path);
    final dir = (await getTemporaryDirectory()).path;
    final stat = file.statSync();
    final id = sha1.convert(
      utf8.encode('$path|${stat.size}|${stat.modified.toIso8601String()}'),
    );
    final kept = File('$dir${Platform.pathSeparator}encore_wave_$id');
    if (kept.existsSync()) return kept.readAsBytes();
    final plays = await PlayableFile.of(path);
    final heard = Platform.isWindows
        ? await AudioEngine.shared.loudness(
            plays,
            math.max(1, length.inMilliseconds * perSecond ~/ 1000),
          )
        : await _peaks(File(plays), File('${kept.path}.part'));
    if (heard == null || heard.isEmpty) return null;
    final shape = scaled(heard);
    await kept.writeAsBytes(shape);
    return shape;
  }

  /// [heard] as shares of its loudest.
  @visibleForTesting
  static WaveShape scaled(List<double> heard) {
    final loudest = heard.fold(0.0, math.max);
    if (loudest <= 0) return Uint8List(heard.length);
    return Uint8List.fromList([
      for (final v in heard) (v / loudest * 255).round().clamp(0, 255),
    ]);
  }

  static Future<List<double>?> _peaks(File audio, File to) async {
    try {
      await JustWaveform.extract(
        audioInFile: audio,
        waveOutFile: to,
        zoom: const WaveformZoom.pixelsPerSecond(perSecond),
      ).firstWhere((p) => p.progress >= 1).timeout(const Duration(minutes: 1));
      return peaksOf(await to.readAsBytes());
    } finally {
      if (to.existsSync()) await to.delete();
    }
  }

  /// The loudest of each stretch in a file of the audiowaveform format: a
  /// header of five 32-bit numbers (the second tells 8 from 16 bits), then
  /// the lowest and highest sample of each stretch.
  @visibleForTesting
  static List<double> peaksOf(Uint8List file) {
    const header = 20;
    if (file.length < header) return const [];
    final data = ByteData.sublistView(file);
    final bytes = data.getUint32(4, Endian.little) == 0 ? 2 : 1;
    int sample(int at) =>
        bytes == 2 ? data.getInt16(at, Endian.little) : data.getInt8(at);
    return [
      for (var i = header; i + 2 * bytes <= file.length; i += 2 * bytes)
        math.max(sample(i).abs(), sample(i + bytes).abs()).toDouble(),
    ];
  }
}
