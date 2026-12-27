import 'dart:io';

import 'package:encore_sheets/core/system_share.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';

const _paths = MethodChannel('plugins.flutter.io/path_provider');
const _share = MethodChannel('dev.fluttercommunity.plus/share');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory tmp;
  late List<Map<Object?, Object?>> calls;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('encore-share-');
    calls = [];
    shareAsOnWindows = true;
    messenger
      ..setMockMethodCallHandler(_paths, (_) async => tmp.path)
      ..setMockMethodCallHandler(_share, (call) async {
        calls.add(call.arguments as Map);
        return 'dev.fluttercommunity.plus/share/unavailable';
      });
  });

  tearDown(() {
    shareAsOnWindows = null;
    messenger
      ..setMockMethodCallHandler(_paths, null)
      ..setMockMethodCallHandler(_share, null);
    tmp.deleteSync(recursive: true);
  });

  test('Windows gets paths it can open', () async {
    await systemShare(
      ShareParams(
        files: [
          XFile.fromData(Uint8List.fromList([1, 2]), name: 'a.pdf'),
          XFile('C:/music/b.mp3'),
        ],
        fileNameOverrides: ['Waltz.pdf', 'b.mp3'],
      ),
    );
    final [made, own] = (calls.single['paths']! as List).cast<String>();
    expect(made, endsWith(r'\Waltz.pdf'));
    expect(made, isNot(contains('/')));
    expect(own, r'C:\music\b.mp3');
    if (Platform.isWindows) expect(File(made).readAsBytesSync(), [1, 2]);
  });

  test('nothing of one share is left in the next', () async {
    await systemShare(ShareParams(text: 'A log', subject: 'Diagnostics'));
    await systemShare(ShareParams(files: [XFile('C:/b.mp3')]));
    // Windows keeps what isn't mentioned.
    final [first, second] = calls;
    expect(first['paths'], isEmpty);
    expect(first['uri'], '');
    expect((second['text'], second['subject'], second['uri']), ('', '', ''));
    expect(second['title'], 'b.mp3');
  });
}
