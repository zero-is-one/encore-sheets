import 'dart:io';

import 'package:encore_sheets/features/share/share_export.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _paths = MethodChannel('plugins.flutter.io/path_provider');
const _share = MethodChannel('dev.fluttercommunity.plus/share');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory tmp;
  late List<String> shared;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('encore-share-file-');
    shared = [];
    messenger
      ..setMockMethodCallHandler(_paths, (_) async => tmp.path)
      ..setMockMethodCallHandler(_share, (call) async {
        shared.addAll(((call.arguments as Map)['paths'] as List).cast());
        return '';
      });
  });

  tearDown(() {
    messenger
      ..setMockMethodCallHandler(_paths, null)
      ..setMockMethodCallHandler(_share, null);
    tmp.deleteSync(recursive: true);
  });

  String nameOf(String path) => path.split(RegExp(r'[\\/]')).last;

  test('audio goes out under its name in the app', () async {
    final file = File('${tmp.path}/k3x9.mp3')..writeAsStringSync('music');
    await shareAudioFile(file.path, 'Waltz: slow');
    expect(nameOf(shared.single), 'Waltz- slow.mp3');
    expect(File(shared.single).readAsStringSync(), 'music');
    expect(file.existsSync(), isTrue);
  });

  test('a file called so already is shared itself', () async {
    final file = File('${tmp.path}/Backup.zip')..writeAsStringSync('all');
    await shareFile(file.path, 'Backup.zip', 'application/zip');
    expect(
      shared.single.replaceAll(r'\', '/'),
      file.path.replaceAll(r'\', '/'),
    );
  });
}
