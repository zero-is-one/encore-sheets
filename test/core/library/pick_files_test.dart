import 'dart:io';

import 'package:encore_sheets/core/library/pick_files.dart';
import 'package:encore_sheets/core/library/pick_pdf.dart';
import 'package:encore_sheets/features/backup/backup_actions.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// On Android the app's own picker copies the files: under their own names,
/// and never through memory.
void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const ours = MethodChannel('encore/file_picker');
  const plugin = MethodChannel('plugins.flutter.io/file_selector');
  const music = XTypeGroup(
    label: 'Music',
    extensions: ['musicxml', 'abc'],
    mimeTypes: ['application/octet-stream'],
  );
  final asked = <Map<Object?, Object?>>[];

  void answer(List<String>? paths) =>
      messenger.setMockMethodCallHandler(ours, (call) async {
        asked.add(call.arguments as Map<Object?, Object?>);
        return paths;
      });

  setUp(() {
    asked.clear();
    messenger.setMockMethodCallHandler(
      plugin,
      (_) async => [
        '${Directory.systemTemp.path}${Platform.pathSeparator}plugin.bin',
      ],
    );
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(ours, null);
    messenger.setMockMethodCallHandler(plugin, null);
  });

  final sep = Platform.pathSeparator;

  test('several files keep their names', () async {
    answer([
      'cache${sep}1${sep}Gavotte.musicxml',
      'cache${sep}2${sep}Reel.abc',
    ]);
    final files = await pickFiles(const [music], toImport: true);
    expect([for (final f in files) f.name], ['Gavotte.musicxml', 'Reel.abc']);
    expect(asked.single, {
      'mimeTypes': ['application/octet-stream'],
      'extensions': ['musicxml', 'abc'],
      'multiple': true,
      'toImport': true,
    });
  });

  test('a backup and a PDF are picked the same way', () async {
    answer(['cache${sep}1${sep}Library.zip']);
    expect((await pickBackup())!.path, endsWith('Library.zip'));
    expect((await pickPdf())!.name, 'Library.zip');
    expect([for (final a in asked) a['multiple']], [false, false]);
  });

  test('cancelled', () async {
    answer(null);
    expect(await pickFiles(const [music]), isEmpty);
    expect(await pickFile(const [music]), isNull);
  });

  test('elsewhere the plugin picks', () async {
    answer(['ours.abc']);
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    expect((await pickFiles(const [music])).single.name, 'plugin.bin');
    expect(asked, isEmpty);
  });
}
