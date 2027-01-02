import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/browse/browse_models.dart';
import 'package:encore_sheets/features/reader/browse/setlists_popover.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';
import '../../../helpers/row_menu.dart';

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(1200, 1000),
  Setlist? setlist,
  ValueChanged<Setlist?>? onEdit,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: SetlistsPopover(
          setlist: setlist,
          top: 0,
          onDismiss: () {},
          onEdit: onEdit ?? (_) {},
          onNewTab: (_) {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// The grip on [name]'s row.
Finder _grip(WidgetTester tester, String name) {
  final y = tester.getCenter(find.text(name)).dy;
  return find.byElementPredicate((e) {
    final w = e.widget;
    if (w is! Icon || w.icon != TablerIcons.grip_vertical) return false;
    final box = e.renderObject! as RenderBox;
    return (box.localToGlobal(box.size.center(Offset.zero)).dy - y).abs() < 8;
  });
}

/// Drags [name] by its dots to [to], without letting go.
Future<TestGesture> _drag(WidgetTester tester, String name, Offset to) async {
  final from = tester.getCenter(_grip(tester, name));
  final gesture = await tester.startGesture(from);
  await tester.pump();
  await gesture.moveBy(const Offset(0, 30));
  await tester.pump();
  await gesture.moveTo(Offset(from.dx, to.dy));
  await tester.pump();
  return gesture;
}

void main() {
  late Map<String, Setlist> made;
  Library lib() => Library.shared;
  String folder(String name) => lib().setlistById(made[name]!.id)!.folder;

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    Library.shared = Library.sample();
    lib().deleteSetlists([for (final l in lib().setlists) l.id]);
    made = {
      for (final (name, folder) in [
        ('Smith', 'Weddings › 2027'),
        ('Jones', 'Weddings'),
        ('Loose', ''),
        ('Other', ''),
      ])
        name: lib().saveSetlist(
          Setlist(
            id: 'new',
            name: name,
            meta: '',
            scoreIds: const [],
            folder: folder,
          ),
        ),
    };
    SetlistBrowse.shared.sortBy(SetlistSort.mine);
  });

  test('the list starts sorted by name', () {
    expect(SetlistBrowse().sort, SetlistSort.name);
  });

  testWidgets('a tap opens a folder in place, and closes it', (tester) async {
    await _pump(tester);
    expect(find.text('Jones'), findsNothing);
    await _tap(tester, find.text('Weddings'));
    expect(find.text('Jones'), findsOneWidget);
    expect(find.text('Smith'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Jones')).dx,
      greaterThan(tester.getTopLeft(find.text('Loose')).dx),
    );
    await _tap(tester, find.text('Weddings'));
    expect(find.text('Jones'), findsNothing);
  });

  testWidgets('the setlist being read shows in its folder', (tester) async {
    await _pump(tester, setlist: made['Smith']);
    expect(find.text('Smith'), findsOneWidget);
  });

  testWidgets('a search finds inside closed folders, saying where', (
    tester,
  ) async {
    SetlistBrowse.shared.sortBy(SetlistSort.played);
    await _pump(tester);
    expect(find.textContaining('Weddings › 2027'), findsOneWidget);
    expect(find.byIcon(TablerIcons.folder), findsNothing);
  });

  testWidgets('dots drag a setlist into a folder, only in Manual order', (
    tester,
  ) async {
    await _pump(tester);
    final drag = await _drag(
      tester,
      'Loose',
      tester.getCenter(find.text('Weddings')),
    );
    await drag.up();
    await tester.pumpAndSettle();
    expect(folder('Loose'), 'Weddings');

    SetlistBrowse.shared.sortBy(SetlistSort.name);
    await _pump(tester, size: const Size(800, 1000));
    expect(find.byIcon(TablerIcons.grip_vertical), findsNothing);
  });

  testWidgets('dots reorder, and the order stays', (tester) async {
    await _pump(tester);
    final target = tester.getCenter(find.text('Loose')) - const Offset(0, 12);
    final drag = await _drag(tester, 'Other', target);
    await drag.up();
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(find.text('Other')).dy,
      lessThan(tester.getCenter(find.text('Loose')).dy),
    );
  });

  testWidgets('holding over a closed folder opens it; a cancelled drag '
      'moves nothing', (tester) async {
    await _pump(tester);
    final drag = await _drag(
      tester,
      'Other',
      tester.getCenter(find.text('Weddings')),
    );
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump();
    expect(find.text('Jones'), findsOneWidget);
    await drag.cancel();
    await tester.pumpAndSettle();
    expect(folder('Other'), '');
  });

  testWidgets('+ starts a new setlist at once', (tester) async {
    final edited = <Setlist?>[];
    await _pump(tester, onEdit: edited.add);
    await _tap(tester, find.byTooltip('New setlist'));
    expect(edited, [null]);
  });

  testWidgets('Move to folder makes a folder; its menu renames and deletes '
      'it', (tester) async {
    await _pump(tester, size: const Size(500, 900));
    await tester.tap(rowMenuButton('Loose'));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Move to folder…'));
    await _tap(tester, find.text('New folder…'));
    await tester.enterText(find.byType(TextField).last, 'Church');
    await _tap(tester, find.text('Add'));
    expect(find.text('Church'), findsOneWidget);
    expect(folder('Loose'), 'Church');

    await tester.longPress(find.text('Weddings'));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Rename'));
    await tester.enterText(find.byType(TextField).last, 'Church');
    await _tap(tester, find.text('Rename'));
    expect(folder('Jones'), 'Weddings');
    expect(find.textContaining('already a folder'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();

    await tester.longPress(find.text('Weddings'));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Delete folder'));
    expect(folder('Jones'), '');
    await _tap(tester, find.text('Undo'));
    expect(folder('Jones'), 'Weddings');
  });

  testWidgets('a setlist\'s menu moves it to a folder, which opens', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(rowMenuButton('Loose'));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Move to folder…'));
    await _tap(tester, find.text('2027'));
    expect(folder('Loose'), 'Weddings › 2027');
    expect(find.text('Loose'), findsOneWidget);
    expect(find.text('Smith'), findsOneWidget);
  });

  testWidgets('Select all opens the folders', (tester) async {
    await _pump(tester);
    await _tap(tester, find.byTooltip('Select'));
    await _tap(tester, find.text('Select all'));
    expect(find.text('4 selected'), findsOneWidget);
    expect(find.text('Smith'), findsOneWidget);
  });
}
