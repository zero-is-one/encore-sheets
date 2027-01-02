import 'dart:io';

import 'package:encore_sheets/core/library/pick_files.dart';
import 'package:encore_sheets/core/library/pick_folder.dart';
import 'package:encore_sheets/core/library/pick_pdf.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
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
  final sep = Platform.pathSeparator;
  final asked = <Map<Object?, Object?>>[];

  void answer(List<String?>? paths) =>
      messenger.setMockMethodCallHandler(ours, (call) async {
        if (call.method == 'files') return paths;
        if (paths == null) return null;
        asked.add(call.arguments as Map<Object?, Object?>);
        return [for (final p in paths) p?.split(sep).last ?? ''];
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

  test('several files keep their names', () async {
    answer([
      'cache${sep}1${sep}Gavotte.musicxml',
      'cache${sep}2${sep}Reel.abc',
    ]);
    final coming = await pickFilesToImport(const [music]);
    expect(coming.names, ['Gavotte.musicxml', 'Reel.abc']);
    final files = (await coming.files)!;
    expect([for (final f in files) f!.name], ['Gavotte.musicxml', 'Reel.abc']);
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

  test('one that can’t be read: an import goes on without it', () async {
    answer(['cache${sep}1${sep}Reel.abc', null]);
    final files = await (await pickFilesToImport(const [music])).files;
    expect([for (final f in files!) f?.name], ['Reel.abc', null]);
    await expectLater(
      pickFiles(const [music]),
      throwsA(isA<PlatformException>()),
    );
  });

  test('cancelled', () async {
    answer(null);
    expect(await pickFiles(const [music]), isEmpty);
    expect(await pickFile(const [music]), isNull);
    expect((await pickFilesToImport(const [music])).names, isEmpty);
  });

  test('elsewhere the plugin picks', () async {
    answer(['ours.abc']);
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    expect((await pickFiles(const [music])).single.name, 'plugin.bin');
    expect(asked, isEmpty);
  });

  group('on a computer', () {
    late Directory tmp;
    late Directory music1;
    final starts = <Object?>[];
    List<String>? picks;

    setUp(() async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      tmp = Directory.systemTemp.createTempSync('pick_folder');
      music1 = Directory('${tmp.path}${sep}music')..createSync();
      await AppStorage.locate(dir: tmp);
      starts.clear();
      messenger.setMockMethodCallHandler(plugin, (call) async {
        starts.add((call.arguments as Map)['initialDirectory']);
        return picks;
      });
    });
    tearDown(() {
      AppStorage.reset();
      tmp.deleteSync(recursive: true);
    });

    test('every picker starts where files were last picked', () async {
      picks = ['${music1.path}${sep}Reel.abc'];
      await pickFiles(const [music]);
      picks = null;
      await pickPdf();
      await pickFilesToImport(const [music]);
      expect(starts, [null, music1.path, music1.path]);
    });

    test('a place asked for by name isn’t remembered', () async {
      picks = ['${music1.path}${sep}Reel.abc'];
      await pickFilesToImport(const [music], initialDirectory: tmp.path);
      await pickFile(const [music]);
      expect(starts, [tmp.path, null]);
    });

    test('a folder that’s gone is left out', () async {
      picks = ['${music1.path}${sep}Reel.abc'];
      await pickFile(const [music]);
      music1.deleteSync();
      expect(await PickFolder.last(), isNull);
    });
  });
}
