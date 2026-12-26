import 'dart:async';

import 'package:encore_sheets/features/import/other_apps/other_app.dart';
import 'package:encore_sheets/features/import/other_apps/widgets/other_app_import_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

/// Records what the dialog asked for, and finishes when told to.
class _FakeSource implements OtherAppSource {
  OtherAppChoices? choices;
  final finish = Completer<void>();
  var stopped = false;
  var disposed = false;

  @override
  Future<OtherAppResult> run(
    OtherAppChoices choices, {
    required void Function(OtherAppProgress p) progress,
    required bool Function() cancelled,
  }) async {
    this.choices = choices;
    progress((done: 1, total: 3, name: 'Reel'));
    await finish.future;
    stopped = cancelled();
    return OtherAppResult()
      ..scores = 1
      ..duplicates = 2
      ..cancelled = stopped
      ..note(OtherAppNote.midi, 2);
  }

  @override
  Future<void> dispose() async => disposed = true;
}

Future<void> _openReal(WidgetTester tester, _FakeSource source) async {
  final backup = OtherAppBackup(
    app: OtherApp.mobileSheets,
    name: 'Mine',
    counts: const {OtherAppPart.scores: 3, OtherAppPart.setlists: 1},
    collections: 2,
    sameTitles: const ['Reel', 'Jig'],
    source: source,
  );
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showOtherAppImport(context, backup),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _open(WidgetTester tester) async {
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showOtherAppImport(
              context,
              OtherAppBackup.placeholder(OtherApp.mobileSheets),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('reviews what the backup holds before importing', (tester) async {
    await _open(tester);

    expect(find.text('MOBILESHEETS BACKUP'), findsOneWidget);
    expect(find.text('Scores and their files'), findsOneWidget);
    expect(find.text('412'), findsOneWidget);
    expect(find.text('1,920'), findsOneWidget);
    expect(find.text('Audio files'), findsOneWidget);
    expect(find.textContaining('17 scores are already'), findsOneWidget);
    expect(find.text('Import 395 scores'), findsOneWidget);

    // Leaving the scores out drops the count and the duplicates note.
    await tester.tap(find.text('Scores and their files'));
    await tester.pump();
    expect(find.text('Import'), findsOneWidget);
    expect(find.textContaining('17 scores are already'), findsNothing);
    // …and says where the other parts go instead.
    expect(
      find.textContaining('onto the 17 matching scores in your library'),
      findsOneWidget,
    );

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Scores and their files'), findsNothing);
  });

  testWidgets('taken away by a link, it goes on, and says how it went', (
    tester,
  ) async {
    final source = _FakeSource();
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      LocalizedApp(navigatorKey: nav, home: const Text('home')),
    );
    var returned = false;
    unawaited(
      showOtherAppImport(
        nav.currentContext!,
        OtherAppBackup(
          app: OtherApp.mobileSheets,
          name: 'Mine',
          counts: const {OtherAppPart.scores: 3},
          source: source,
        ),
      ).then((_) => returned = true),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Import 3 scores'));
    await tester.pump();
    nav.currentState!
        .pushAndRemoveUntil(
          MaterialPageRoute<void>(builder: (_) => const Text('link')),
          (_) => false,
        )
        .ignore();
    await tester.pumpAndSettle();
    expect(find.byType(OtherAppImportView, skipOffstage: false), findsNothing);
    // Still reading the backup.
    expect(source.disposed, isFalse);
    expect(returned, isFalse);

    source.finish.complete();
    await tester.pumpAndSettle();
    expect(source.disposed, isTrue);
    expect(returned, isTrue);
    expect(find.text('1 score and no setlists imported'), findsOneWidget);
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(find.textContaining('MIDI messages on 2 scores'), findsOneWidget);
    await tester.tap(find.text('Show in library'));
    await tester.pumpAndSettle();
    expect(find.text('link'), findsOneWidget);
  });

  testWidgets('says when only the files can be read', (tester) async {
    final backup = OtherAppBackup(
      app: OtherApp.forScore,
      name: 'Mine',
      counts: const {OtherAppPart.scores: 2},
      onlyFiles: true,
      source: _FakeSource(),
    );
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showOtherAppImport(context, backup),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('FORSCORE BACKUP'), findsOneWidget);
    expect(
      find.textContaining('list of titles and setlists couldn’t be read'),
      findsOneWidget,
    );
    expect(find.text('Import 2 scores'), findsOneWidget);
  });

  testWidgets('shows progress, then what was imported', (tester) async {
    await _open(tester);
    await tester.tap(find.text('Import 395 scores'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Importing scores…'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    expect(find.text('395 scores and 38 setlists imported'), findsOneWidget);
    expect(find.text('3 files were missing from the backup'), findsOneWidget);
    await tester.tap(find.text('Show in library'));
    await tester.pumpAndSettle();
    expect(find.text('Show in library'), findsNothing);
  });

  testWidgets('asks about collections and same titles, then runs', (
    tester,
  ) async {
    final source = _FakeSource();
    await _openReal(tester, source);
    expect(find.text('2 collections, as'), findsOneWidget);
    expect(find.text('Tags'), findsOneWidget);

    await tester.tap(find.text('Tags'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Libraries').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Import 3 scores'));
    await tester.pumpAndSettle();
    expect(find.text('2 titles are already in your library'), findsOneWidget);
    await tester.tap(find.text('Jig'));
    await tester.pump();
    await tester.tap(find.text('Import 2 scores'));
    await tester.pump();

    expect(source.choices!.collectionsAs, CollectionsAs.libraries);
    expect(source.choices!.skipTitles, {'Jig'});
    expect(find.text('1 of 3'), findsOneWidget);

    await tester.tap(find.text('Stop'));
    await tester.pump();
    source.finish.complete();
    await tester.pumpAndSettle();
    expect(source.stopped, isTrue);
    expect(find.text('1 score and no setlists imported'), findsOneWidget);
    expect(find.textContaining('Stopped.'), findsOneWidget);
    expect(find.textContaining('2 scores were already'), findsOneWidget);
    expect(
      find.text('MIDI messages on 2 scores were not imported'),
      findsOneWidget,
    );
  });
}
