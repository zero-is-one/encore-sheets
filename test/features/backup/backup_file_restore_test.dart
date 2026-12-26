import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/midi/midi_message.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/core/unsaved_work.dart';
import 'package:encore_sheets/core/widgets/score_document.dart';
import 'package:encore_sheets/features/backup/backup_actions.dart';
import 'package:encore_sheets/features/backup/places/backup_places.dart';
import 'package:encore_sheets/features/backup/places/copy_zip.dart';
import 'package:encore_sheets/features/backup/places/library_restore.dart';
import 'package:encore_sheets/features/midi/midi_hub.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/settings/prefs_store.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tabs.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../helpers/localized_app.dart';

/// [_file], which takes only the start of what's written to it the first
/// [times].
class _FailingFile implements File {
  _FailingFile(this._file, {required this.times});

  final File _file;
  int times;

  @override
  String get path => _file.path;

  @override
  Uri get uri => _file.uri;

  @override
  bool existsSync() => _file.existsSync();

  @override
  void deleteSync({bool recursive = false}) => _file.deleteSync();

  @override
  Future<File> copy(String newPath) => _file.copy(newPath);

  @override
  IOSink openWrite({
    FileMode mode = FileMode.write,
    Encoding encoding = utf8,
  }) => times-- > 0 ? IOSink(_Half(_file)) : _file.openWrite();

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Half implements StreamConsumer<List<int>> {
  _Half(this._file);

  final File _file;

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    _file.writeAsBytesSync([1, 2, 3]);
    await stream.drain<void>();
    throw FileSystemException('No space left', _file.path);
  }

  @override
  Future<void> close() async {}
}

/// Restoring a backup file over a library whose score is open behind it.
void main() {
  late Directory tmp;
  late File zip;
  const score = Score(id: 1, title: 'One', file: 'scores/1.pdf');

  setUpAll(pdfrxInitialize);

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    tmp = await Directory.systemTemp.createTemp('encore_file_restore');
    zip = File('${tmp.path}/backup.zip');
    await AppStorage.init(dir: tmp);
    await Library.load();
    await Library.replaceWith(Library.fromJson({'scores': <Object?>[]}));
    AppStorage.file(score.file!)
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(
        File('assets/test_scores/minuet_in_g.pdf').readAsBytesSync(),
      );
    Library.shared.add(score);
    ReaderMemory.lastPage = {};
    BackupPlaces.shared = BackupPlaces();
    LibraryRestore.shared = LibraryRestore();
  });

  tearDown(() async {
    BackupPlaces.shared = BackupPlaces();
    LibraryRestore.shared = LibraryRestore();
    await Library.close();
    AppStorage.reset();
    Library.shared = Library.sample();
    ReaderMemory.lastPage = {};
    await tmp.delete(recursive: true);
  });

  /// [score] open, with a field in place of the restore card.
  Future<void> openScore(WidgetTester tester) async {
    await tester.pumpWidget(
      LocalizedApp(
        home: ScoreDocumentBuilder(
          score: score,
          builder: (_, document) => document == null
              ? const Text('loading')
              : Material(
                  child: Column(
                    children: [
                      Text('open ${document.pages.length}'),
                      const TextField(),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Future<void> settle(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 300 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(done(), isTrue);
  }

  bool isOpen() => find.textContaining('open ').evaluate().isNotEmpty;

  /// Whether nothing has [score]'s PDF open (Windows won't move it then).
  bool isLetGo() {
    final f = AppStorage.file(score.file!);
    try {
      f.renameSync('${f.path}.moved').renameSync(f.path);
      return true;
    } on FileSystemException {
      return false;
    }
  }

  test('a backup file is made without another beside it, the one there '
      'staying when that fails', () async {
    final scratch = Directory('${tmp.path}/scratch');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final docs = Directory('${tmp.path}/docs')..createSync();
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => call.method == 'getApplicationDocumentsDirectory'
          ? docs.path
          : scratch.path,
    );
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    zip.writeAsStringSync('before');
    // Nothing can be written there.
    Directory('${zip.path}.partial').createSync();

    await expectLater(
      writeByWay(zip, (_) => throw const FileSystemException('full')),
      throwsA(isA<FileSystemException>()),
    );
    expect(zip.readAsStringSync(), 'before');

    final bytes = await writeByWay(zip, Backups.writeFull);
    expect(zip.lengthSync(), bytes);
    expect((await Backups.infoOf(zip)).scores, 1);
    expect(scratch.listSync(), isEmpty);
    expect(docs.listSync(), isEmpty);

    // Room runs out, or the drive goes, while it's copied there.
    zip.writeAsStringSync('before');
    Future<void> fails(File chosen) => expectLater(
      writeByWay(chosen, Backups.writeFull),
      throwsA(isA<FileSystemException>()),
    );
    await fails(_FailingFile(zip, times: 1));
    expect(zip.readAsStringSync(), 'before');
    expect([...scratch.listSync(), ...docs.listSync()], isEmpty);
    // It can't be put back: what was there isn't lost, however often, and
    // the error says where it is.
    for (final what in ['before', 'later']) {
      zip.writeAsStringSync(what);
      late EarlierBackupMoved moved;
      try {
        await writeByWay(_FailingFile(zip, times: 2), Backups.writeFull);
        fail('It was written');
      } on EarlierBackupMoved catch (e) {
        moved = e;
      }
      expect(moved.cause, isA<FileSystemException>());
      expect(File(moved.path).parent.path, docs.path);
      expect(File(moved.path).readAsStringSync(), what);
    }
    await scratchFolder('backup');
    expect(docs.listSync(), hasLength(2));
    // It can't be set aside: nothing is written over it.
    zip.writeAsStringSync('before');
    docs.renameSync('${docs.path}-gone');
    await fails(_FailingFile(zip, times: 0));
    expect(zip.readAsStringSync(), 'before');
    Directory('${docs.path}-gone').renameSync(docs.path);

    // Half of a new one goes.
    final other = File('${tmp.path}/other.zip');
    await fails(_FailingFile(other, times: 1));
    expect(other.existsSync(), isFalse);
  });

  testWidgets('goes through, what is on screen staying', (tester) async {
    await tester.runAsync(() => Backups.writeFull(zip));
    await openScore(tester);
    await settle(tester, isOpen);
    await tester.enterText(find.byType(TextField), 'kept');
    await tester.runAsync(() => restoreBackupFile(zip));
    await tester.pump();
    expect(find.text('kept'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('one that fails opens the score again', (tester) async {
    zip.writeAsStringSync('not a backup');
    await openScore(tester);
    await settle(tester, isOpen);
    await tester.enterText(find.byType(TextField), 'kept');
    final before = scoreDocumentRef(score).resolveListenable().document;
    expect(before, isNotNull);
    Object? error;
    await tester.runAsync(() async {
      try {
        await restoreBackupFile(zip);
      } on Object catch (e) {
        error = e;
      }
    });
    expect(error, isNotNull);
    PdfDocument? now() => scoreDocumentRef(score).resolveListenable().document;
    await settle(tester, () => now() != null);
    expect(now(), isNot(same(before)));
    expect(find.text('kept'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await settle(tester, isLetGo);
    await tester.pump(const Duration(seconds: 1));
  });

  test('its settings and last pages are not saved over by those in memory; '
      'nothing stays of the old library', () async {
    ReaderMemory.lastPage = {1: 2, -3: 1};
    AppStorage.write('prefs', PrefsStore.toJson());
    await Backups.writeFull(zip);

    PrefsStore.load();
    addTearDown(() => AppStorage.beforeFlush.remove(PrefsStore.save));
    ReaderMemory.lastPage
      ..[1] = 7
      ..[5] = 3;
    await restoreBackupFile(zip);
    // As when the app is hidden just then.
    await AppStorage.flush();
    PrefsStore.load();
    expect(ReaderMemory.lastPage, {1: 2, -3: 1});

    // Without the settings, still not another library's pages.
    ReaderMemory.lastPage[5] = 3;
    await restoreBackupFile(zip, settings: false);
    await AppStorage.flush();
    PrefsStore.load();
    expect(ReaderMemory.lastPage, {1: 2, -3: 1});
  });

  testWidgets('practice tools open behind it save nothing over what came '
      'back', (tester) async {
    LibraryAudio track(String name) => AudioLibrary.shared.adopt(
      name: name,
      file: 'audio/library/$name.mp3',
      length: const Duration(seconds: 5),
      scores: {1},
    );
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      LocalizedApp(
        home: Navigator(
          key: key,
          onGenerateRoute: (_) => null,
          onGenerateInitialRoutes: (_, _) => [
            PageRouteBuilder<void>(pageBuilder: (_, _, _) => const SizedBox()),
          ],
        ),
      ),
    );
    final tabs = ReaderTabs.shared..add(score);
    addTearDown(tabs.reset);
    await tester.runAsync(() async {
      track('kept');
      final open = PracticeTools(scoreId: 1)..metronome.setBpm(66);
      final practice = AppStorage.read('practice/1')!;
      final library = AppStorage.read('audio/library')!;
      // Changed since the backup, with another track loaded.
      open.audio
        ..addFromLibrary([track('since').id])
        ..library.detach(AudioLibrary.shared.items.first.id, 1);
      open.metronome.setBpm(120);
      AppStorage.write('practice/1', practice);
      AppStorage.write('audio/library', library);
      reloadAfterRestore(key.currentState!).ignore();
      for (var i = 0; i < 100 && tabs.tabs.isNotEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      open
        ..metronome.setBpm(90)
        ..dispose();
      await AppStorage.flush();
      expect(AppStorage.read('practice/1'), practice);
    });
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  test('a practice note being typed stays with the replaced library', () async {
    addTearDown(() {
      ScoreMarks.forget(1);
      UnsavedWork.savers.clear();
      UnsavedWork.closers.clear();
    });
    await Backups.writeFull(zip);
    List<String> notes() => [for (final n in ScoreMarks.of(1).notes) n.text];

    final typed = ScoreMarks.of(1)..noteDraft = 'Not added yet';
    // The field it's typed in is still there, behind the restore.
    void shown() {}
    typed.addListener(shown);
    addTearDown(() => typed.removeListener(shown));
    await restoreBackupFile(zip);
    typed
      ..noteDraft = 'Typed since'
      ..zoomed();
    // The app is closed before it has been read again, and after.
    await UnsavedWork.saveAll();
    expect(AppStorage.read('marks/1')?['notes'], isNull);
    ScoreMarks.of(1).noteDraft = 'Typed before it was read again';
    await reloadSaved();
    await UnsavedWork.saveAll();
    expect(AppStorage.read('marks/1')?['notes'], isNull);
    expect(notes(), isEmpty);

    // Undoing the restore brings back what was typed.
    final before = (await Backups.snapshots()).firstWhere(
      (s) => s.reason == Backups.beforeRestore,
    );
    await restoreBackupFile(before.file);
    await reloadSaved();
    expect(notes(), ['Not added yet']);
  });

  testWidgets("an open score's undo steps go with the replaced library", (
    tester,
  ) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      LocalizedApp(
        home: Navigator(
          key: key,
          onGenerateRoute: (_) => null,
          onGenerateInitialRoutes: (_, _) => [
            PageRouteBuilder<void>(pageBuilder: (_, _, _) => const SizedBox()),
          ],
        ),
      ),
    );
    ReaderTabs.shared.add(score);
    addTearDown(ReaderTabs.shared.reset);
    // The reader behind it shows the ink, now as blank as the restored one.
    void shown() {}
    final had = ScoreInk.of(1)
      ..addListener(shown)
      ..add(
        0,
        const InkItem(
          kind: InkKind.pen,
          layer: 0,
          color: Color(0xFF111111),
          width: 2,
          points: [Offset(0.1, 0.1), Offset(0.2, 0.2)],
        ),
      )
      ..setPage(0, []);
    addTearDown(ScoreInk.clearCache);
    addTearDown(() => had.removeListener(shown));
    await tester.runAsync(() async {
      reloadAfterRestore(key.currentState!).ignore();
      for (var i = 0; i < 100 && ReaderTabs.shared.tabs.isNotEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    expect(ScoreInk.of(1).canUndo, isFalse);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the tabs go, and MIDI of scores the backup says nothing of', (
    tester,
  ) async {
    final hub = MidiHub.shared;
    hub.of(1).messages.add(const MidiMessage(MidiKind.bankProgram, value: 5));
    ReaderTabs.shared
      ..add(score)
      ..add(score);
    addTearDown(ReaderTabs.shared.reset);
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      LocalizedApp(
        home: Navigator(
          key: key,
          onGenerateRoute: (_) => null,
          onGenerateInitialRoutes: (_, _) => [
            PageRouteBuilder<void>(pageBuilder: (_, _, _) => const SizedBox()),
          ],
        ),
      ),
    );
    await tester.runAsync(() async {
      await Library.replaceWith(Library.fromJson({'scores': <Object?>[]}));
      // Until the home screen opens, which stays open.
      reloadAfterRestore(key.currentState!).ignore();
      for (var i = 0; i < 100 && ReaderTabs.shared.tabs.isNotEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    expect(ReaderTabs.shared.tabs, isEmpty);
    expect(hub.scores, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
