import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'ogg_vorbis.dart';
import 'wav_file.dart';

/// The audio files as the [AudioEngine] can play them. It reads most kinds
/// by itself; Ogg Vorbis and AIFF are turned into WAV once, and kept in the
/// cache folder.
abstract final class PlayableFile {
  static final _made = <String, Future<String>>{};

  /// One at a time: several long ones at once would take much memory.
  static Future<void> _last = Future.value();

  /// What to play for the file at [path]. Throws if it isn't there, or is of
  /// a kind it can't read.
  static Future<String> of(String path) async {
    final file = File(path);
    final f = await file.open();
    final List<int> head;
    try {
      head = await f.read(4);
    } finally {
      await f.close();
    }
    final convert = switch (String.fromCharCodes(head)) {
      'OggS' => oggToWav,
      'FORM' => aiffToWav,
      _ => null,
    };
    if (convert == null) return path;
    final stat = file.statSync();
    final id = sha1.convert(
      utf8.encode('$path|${stat.size}|${stat.modified.toIso8601String()}'),
    );
    // Several want it at once: made once.
    return _made['$id'] ??= _make(file, '$id', convert).whenComplete(() {
      _made.remove('$id');
    });
  }

  static Future<String> _make(
    File from,
    String id,
    void Function(File from, File to) convert,
  ) async {
    final dir = (await getTemporaryDirectory()).path;
    final to = '$dir${Platform.pathSeparator}encore_audio_$id.wav';
    if (File(to).existsSync()) return to;
    final before = _last;
    final done = Completer<void>();
    _last = done.future;
    await before;
    // Another window may be making it too.
    final part = '$to.$pid.${identityHashCode(Isolate.current)}.part';
    try {
      await _inBackground(from.path, part, convert);
      await File(part).rename(to);
    } on Object catch (e) {
      debugPrint('Audio: ${from.path}: $e');
      try {
        await File(part).delete();
      } on FileSystemException {
        // It never got that far.
      }
      if (File(to).existsSync()) return to;
      rethrow;
    } finally {
      done.complete();
    }
    return to;
  }

  static Future<void> _inBackground(
    String from,
    String to,
    void Function(File from, File to) convert,
  ) => Isolate.run(() => convert(File(from), File(to)));
}
