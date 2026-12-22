import 'dart:io';

import 'package:encore_sheets/features/reader/practice/audio/sound.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a sound that could not be written is tried again', () async {
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    final dir = Directory.systemTemp.createTempSync('sound_test');
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      clearSoundCache();
      dir.deleteSync(recursive: true);
    });
    var folder = '${dir.path}/missing';
    messenger.setMockMethodCallHandler(channel, (_) async => folder);
    Uint8List make() => Uint8List.fromList([1, 2, 3]);

    await expectLater(cachedSound('a', make), throwsA(anything));
    folder = dir.path;
    final path = await cachedSound('a', make);
    expect(File(path).readAsBytesSync(), [1, 2, 3]);
    // Made once from then on.
    expect(await cachedSound('a', make), path);
  });
}
