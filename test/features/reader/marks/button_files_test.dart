import 'dart:io';

import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/reader/marks/button_files.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/marks/score_marks_json.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;
  final copies = ButtonFiles.copies;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-button-files-');
    await AppStorage.init(dir: Directory('${tmp.path}/app')..createSync());
    ButtonFiles.copies = true;
  });

  tearDown(() async {
    ButtonFiles.copies = copies;
    await AppStorage.flush();
    AppStorage.reset();
    tmp.deleteSync(recursive: true);
  });

  /// A button for a file picked from [tmp], as chosen.
  Future<String> choose(String name) {
    final picked = File('${tmp.path}${Platform.pathSeparator}$name')
      ..writeAsStringSync('music');
    return ButtonFiles.valueFor(XFile(picked.path));
  }

  void save(List<String> values) => AppStorage.write(
    'marks/1',
    marksToJson(
      ScoreMarks.empty(1)
        ..buttons.addAll([
          for (final v in values)
            PageButton(
              page: 0,
              at: const Offset(0.5, 0.5),
              label: '',
              action: ButtonAction.file,
              value: v,
            ),
        ]),
    ),
  );

  test("a button's file stays when the picker's copy goes", () async {
    final value = await choose('Song.mp3');
    File('${tmp.path}/Song.mp3').deleteSync();
    expect(value, endsWith('Song.mp3'));
    expect(File(ButtonFiles.pathOf(value)).readAsStringSync(), 'music');
  });

  test('it is found where the app keeps it now', () async {
    final value = await choose('Song.mp3');
    final before = value.replaceFirst('/app', '/old');
    expect(before, isNot(value));
    expect(ButtonFiles.pathOf(before), value);
    // Any other path is left alone.
    for (final path in ['/music/Song.mp3', 'Song.mp3', '']) {
      expect(ButtonFiles.pathOf(path), path);
    }
  });

  test('where a chosen path goes on working there is no copy', () async {
    ButtonFiles.copies = false;
    expect(
      await choose('Song.mp3'),
      '${tmp.path}${Platform.pathSeparator}Song.mp3',
    );
  });

  test('a copy no button opens goes, but not at once', () async {
    final used = await choose('Used.mp3');
    final gone = await choose('Gone.mp3');
    void launch({Duration later = Duration.zero}) {
      for (final f in [used, gone]) {
        final mark = File('${File(f).parent.path}/.unused');
        if (mark.existsSync()) {
          mark.setLastModifiedSync(DateTime.now().subtract(later));
        }
      }
      ButtonFiles.clearUnused();
    }

    save([used]);
    await AppStorage.flush();
    launch();
    launch(later: const Duration(days: 29));
    expect(File(gone).existsSync(), isTrue);

    // Its button came back, and went again: it starts over.
    save([used, gone]);
    launch(later: const Duration(days: 31));
    save([used]);
    launch();
    expect(File(gone).existsSync(), isTrue);
    launch(later: const Duration(days: 31));
    expect(File(gone).parent.existsSync(), isFalse);
    expect(File(used).existsSync(), isTrue);
  });

  test('a "%" in a name survives the way to Windows', () {
    // What the launcher does with the address, and Windows after it.
    String opened(Uri uri) => Uri.decodeComponent(Uri.decodeComponent('$uri'));
    for (final name in ['My%20Song.txt', 'My Song.txt', '100%.txt']) {
      final uri = fileToLaunch('C:\\Music\\$name', windows: true);
      expect(opened(uri), 'file:///C:/Music/$name');
      final typed = Uri.file('C:\\Music\\$name', windows: true);
      expect(opened(fileToLaunch('$typed', windows: true)), opened(uri));
    }
    expect(
      '${fileToLaunch('/music/My%20Song.txt', windows: false)}',
      'file:///music/My%2520Song.txt',
    );
  });
}
