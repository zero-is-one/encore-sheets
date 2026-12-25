import 'dart:io';

import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// What's saved of a score's audio, and what comes of it when it's opened
/// again or changed elsewhere.
void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('saved_audio_test');
    await AppStorage.init(dir: dir);
  });

  tearDown(() async {
    AppStorage.reset();
    await dir.delete(recursive: true);
  });

  Map<String, Object?> doc(int id) => AppStorage.read('practice/$id')!;

  test('audio picked as the score closed is named for sync', () async {
    const channel = MethodChannel('plugins.flutter.io/file_selector');
    final messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    final file = File('${dir.path}${Platform.pathSeparator}Accompaniment.mp3')
      ..writeAsBytesSync([0]);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final closed = PracticeTools(scoreId: 21);
    messenger.setMockMethodCallHandler(channel, (_) async {
      closed.dispose();
      return [file.path];
    });
    await closed.importAudio(fileTypeLabel: 'Audio');
    expect((doc(21)['track']! as Map)['name'], 'Accompaniment');
  });
}
