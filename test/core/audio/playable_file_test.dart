import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/audio/playable_file.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// An AIFF file of [samples] (their bytes, highest first), or an AIFC one
/// with [kind].
Uint8List aiff(
  List<int> samples, {
  required int bits,
  int channels = 1,
  String? kind,
}) {
  List<int> chunk(String name, List<int> body) => [
    ...name.codeUnits,
    ...(ByteData(4)..setUint32(0, body.length)).buffer.asUint8List(),
    ...body,
    if (body.length.isOdd) 0,
  ];
  final frames = samples.length ~/ (bits ~/ 8 * channels);
  final body = [
    ...(kind == null ? 'AIFF' : 'AIFC').codeUnits,
    ...chunk('NAME', 'odd'.codeUnits),
    ...chunk('COMM', [
      0, channels, 0, 0, 0, frames, 0, bits, //
      // 44100, as an 80-bit number.
      0x40, 0x0e, 0xac, 0x44, 0, 0, 0, 0, 0, 0,
      if (kind != null) ...[...kind.codeUnits, 0, 0],
    ]),
    ...chunk('SSND', [0, 0, 0, 0, 0, 0, 0, 0, ...samples]),
  ];
  return Uint8List.fromList(chunk('FORM', body));
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('playable');
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => dir.path,
    );
  });
  tearDown(() => dir.deleteSync(recursive: true));

  String write(String name, List<int> bytes) =>
      (File('${dir.path}/$name')..writeAsBytesSync(bytes)).path;

  /// The format (kind, channels, rate, bits) and the samples of what's made.
  Future<((int, int, int, int), Uint8List)> wavOf(String path) async {
    final made = File(await PlayableFile.of(path)).readAsBytesSync();
    final d = ByteData.sublistView(made);
    int at16(int i) => d.getUint16(i, Endian.little);
    expect(String.fromCharCodes(made.sublist(0, 4)), 'RIFF');
    expect(d.getUint32(4, Endian.little), made.length - 8);
    return (
      (at16(20), at16(22), d.getUint32(24, Endian.little), at16(34)),
      made.sublist(44, 44 + d.getUint32(40, Endian.little)),
    );
  }

  test('AIFF is played as WAV', () async {
    final (format, sound) = await wavOf(
      write('a.aif', aiff([1, 2, 3, 4, 5, 6, 7, 8], bits: 16, channels: 2)),
    );
    expect(format, (1, 2, 44100, 16));
    expect(sound, [2, 1, 4, 3, 6, 5, 8, 7]);
    final (deep, deepSound) = await wavOf(
      write('b.aiff', aiff([1, 2, 3, 4, 5, 6], bits: 24)),
    );
    expect(deep, (1, 1, 44100, 24));
    expect(deepSound, [3, 2, 1, 6, 5, 4]);
    // 8 bits count from 0 there.
    final (_, small) = await wavOf(write('c.aif', aiff([0, 0x81], bits: 8)));
    expect(small, [0x80, 1]);
    // The other way round already, and numbers with a point.
    final (_, turned) = await wavOf(
      write('d.aif', aiff([1, 2], bits: 16, kind: 'sowt')),
    );
    expect(turned, [1, 2]);
    final (point, pointSound) = await wavOf(
      write('e.aif', aiff([1, 2, 3, 4], bits: 32, kind: 'fl32')),
    );
    expect(point, (3, 1, 44100, 32));
    expect(pointSound, [4, 3, 2, 1]);
  });

  test('Ogg Vorbis is played as WAV', () async {
    final (format, sound) = await wavOf('test/core/audio/tone.ogg');
    expect(format, (1, 2, 22050, 16));
    expect(sound.length, closeTo(22050 * 4, 4000));
    final left = Int16List.sublistView(sound);
    var ups = 0;
    for (var i = 2; i < left.length; i += 2) {
      if (left[i - 2] < 0 && left[i] >= 0) ups++;
    }
    expect(ups, closeTo(440, 5));
  });

  test('Ogg Vorbis: a damaged spot is skipped, a ruin is not played', () async {
    final whole = File('test/core/audio/tone.ogg').readAsBytesSync();
    Uint8List ruined(int from, int to) =>
        Uint8List.fromList(whole)..fillRange(from, to, 0x55);
    final all = (await wavOf('test/core/audio/tone.ogg')).$2.length;
    final (_, sound) = await wavOf(
      write('spot.ogg', ruined(whole.length - 700, whole.length - 600)),
    );
    expect(sound.length, inInclusiveRange(all ~/ 2, all));
    // From the first page with sound on.
    final pages = [
      for (var i = 0; i < whole.length - 4; i++)
        if (String.fromCharCodes(whole.sublist(i, i + 4)) == 'OggS') i,
    ];
    final sounds = pages[2] + 60;
    await expectLater(
      PlayableFile.of(write('ruin.ogg', ruined(sounds, whole.length - 60))),
      throwsFormatException,
    );
  });

  test('it is made once, and nothing is left of one that fails', () async {
    final path = write('a.aif', aiff([1, 2, 3, 4], bits: 16));
    final both = await Future.wait([
      PlayableFile.of(path),
      PlayableFile.of(path),
    ]);
    expect(both.first, both.last);
    final made = File(both.first).lastModifiedSync();
    expect(await PlayableFile.of(path), both.first);
    expect(File(both.first).lastModifiedSync(), made);

    for (final (name, bytes) in [
      ('packed.aif', aiff([1, 2, 3, 4], bits: 16, kind: 'ima4')),
      ('cut.aif', aiff([1, 2, 3, 4], bits: 16).sublist(0, 30)),
      ('opus.ogg', 'OggS and no more'.codeUnits),
    ]) {
      await expectLater(
        PlayableFile.of(write(name, bytes)),
        throwsFormatException,
      );
    }
    expect(
      dir.listSync().where((f) => f.path.contains('encore_audio_')),
      hasLength(1),
    );
  });

  test('other kinds are played as they are', () async {
    final path = write('a.mp3', 'ID3 and the rest'.codeUnits);
    expect(await PlayableFile.of(path), path);
    await expectLater(
      PlayableFile.of('${dir.path}/gone.mp3'),
      throwsA(isA<FileSystemException>()),
    );
  });
}
