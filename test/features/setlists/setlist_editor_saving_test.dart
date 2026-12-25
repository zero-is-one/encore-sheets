import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/unsaved_work.dart';
import 'package:encore_sheets/features/setlists/setlist_editor_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

/// Every way out of the setlist editor, and what it saves.
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => Library.shared = Library.sample());

  late GlobalKey<NavigatorState> navigator;

  Future<void> open(WidgetTester tester, Setlist? setlist) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      LocalizedApp(
        navigatorKey: navigator,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                SetlistEditorScreen.open(context, setlist: setlist),
            // What shows setlists rebuilds as one is saved.
            child: ListenableBuilder(
              listenable: Library.shared,
              builder: (_, _) => Text('host ${Library.shared.setlists.length}'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TextButton));
    await tester.pumpAndSettle();
  }

  Setlist saved(String id) => Library.shared.setlistById(id)!;

  /// Types a name, with the keyboard still up.
  Future<void> name(WidgetTester tester, String now, String next) async {
    await tester.tap(find.text(now).last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, next);
    await tester.pump();
  }

  for (final way in [
    'Done',
    'Back',
    'Play the setlist',
    'link',
    'hidden',
    'closing',
  ]) {
    testWidgets('a name being typed is saved: $way', (tester) async {
      final l = Library.shared.setlists.first;
      await open(tester, l);
      await name(tester, l.name, 'Renamed');
      switch (way) {
        case 'Done':
          await tester.tap(find.text('Done'));
        case 'link':
          navigator.currentState!.pushAndRemoveUntil(
            MaterialPageRoute<void>(
              builder: (_) => ListenableBuilder(
                listenable: Library.shared,
                builder: (_, _) => const Text('other'),
              ),
            ),
            (_) => false,
          );
        case 'closing':
          // The app is about to close.
          expect(await UnsavedWork.save(), isTrue);
          expect(saved(l.id).name, 'Renamed');
        case 'hidden':
          for (final s in [
            AppLifecycleState.inactive,
            AppLifecycleState.hidden,
          ]) {
            tester.binding.handleAppLifecycleStateChanged(s);
          }
          expect(saved(l.id).name, 'Renamed');
          for (final s in [
            AppLifecycleState.inactive,
            AppLifecycleState.resumed,
          ]) {
            tester.binding.handleAppLifecycleStateChanged(s);
          }
        default:
          await tester.tap(find.byTooltip(way));
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(saved(l.id).name, 'Renamed');
      expect(saved(l.id).scoreIds, l.scoreIds);
      expect(saved(l.id).uid, l.uid);
    });
  }

  testWidgets('left unchanged, it is not an edit', (tester) async {
    final l = Library.shared.setlists.first;
    for (final way in [find.text('Done'), find.byTooltip('Play the setlist')]) {
      await open(tester, l);
      await tester.tap(way);
      await tester.pumpAndSettle();
      expect(saved(l.id), same(l));
    }
  });

  testWidgets('deleted meanwhile, it only comes back if it was edited', (
    tester,
  ) async {
    final l = Library.shared.setlists.first;
    for (final way in ['Play the setlist', 'Share']) {
      await open(tester, l);
      Library.shared.deleteSetlists([l.id]);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(way));
      await tester.pumpAndSettle();
      expect(find.byType(SetlistEditorScreen), findsNothing);
      expect(Library.shared.setlistById(l.id), isNull, reason: way);
      expect(Library.shared.isSetlistTrashed(l.id), isTrue);
      Library.shared.recoverSetlist(l.id);
    }

    await open(tester, l);
    Library.shared.deleteSetlists([l.id]);
    await name(tester, l.name, 'Renamed');
    await tester.tap(find.byTooltip('Play the setlist'));
    await tester.pumpAndSettle();
    expect(saved(l.id).name, 'Renamed');
  });

  testWidgets('a new setlist is made once, and not from a blank one', (
    tester,
  ) async {
    final had = Library.shared.setlists.length;
    await open(tester, null);
    navigator.currentState!.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const Text('other')),
      (_) => false,
    );
    await tester.pumpAndSettle();
    expect(Library.shared.setlists, hasLength(had));

    // An emptied name is still a blank setlist.
    await open(tester, null);
    await name(tester, 'Untitled setlist', '');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(Library.shared.setlists, hasLength(had));

    await open(tester, null);
    await name(tester, 'Untitled setlist', 'Mass');
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.enterText(find.byType(TextField).first, 'Mass II');
    await tester.pump();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(Library.shared.setlists, hasLength(had + 1));
    expect(Library.shared.setlists.map((l) => l.name), contains('Mass II'));
  });
}
