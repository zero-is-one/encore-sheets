import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/features/pages/page_editor_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _l10n = lookupAppLocalizations(const Locale('en'));

PageEditorModel _model([int pages = 4]) =>
    PageEditorModel(pageCount: pages, scoreTitle: 'Minuet in G Major');

List<int> _sources(PageEditorModel m) => [
  for (final p in m.pages) p.sourcePage,
];

void main() {
  test('starts with one entry per page, nothing selected', () {
    final m = _model();
    expect(_sources(m), [1, 2, 3, 4]);
    expect(m.selectedCount, 0);
  });

  test('toggle selects and deselects', () {
    final m = _model()..toggle(2);
    expect(m.isSelected(2), isTrue);
    m.toggle(2);
    expect(m.isSelected(2), isFalse);
  });

  test('rotate wraps around in quarter turns', () {
    final m = _model()
      ..toggle(1)
      ..rotateSelected(-1);
    expect(m.pages.first.quarterTurns, 3);
    m
      ..rotateSelected(1)
      ..rotateSelected(1);
    expect(m.pages.first.quarterTurns, 1);
    expect(m.pages[1].quarterTurns, 0);
  });

  test('duplicate puts copies right after the originals', () {
    final m = _model()
      ..toggle(2)
      ..toggle(4)
      ..duplicateSelected();
    expect(_sources(m), [1, 2, 2, 3, 4, 4]);
    expect(m.pages.map((p) => p.id).toSet(), hasLength(6));
  });

  test('delete removes the selection and clears it', () {
    final m = _model()
      ..toggle(1)
      ..toggle(3)
      ..deleteSelected();
    expect(_sources(m), [2, 4]);
    expect(m.selectedCount, 0);
  });

  test('extract names contiguous and scattered selections', () {
    final m = _model()
      ..toggle(2)
      ..toggle(3);
    expect(
      m.extractSelected(_l10n),
      "Extracted 2 pages to 'Minuet in G Major (pages 2–3)'",
    );
    expect(m.selectedCount, 0);
    m
      ..toggle(1)
      ..toggle(4);
    expect(m.extractName, 'Minuet in G Major (pages 1, 4)');
  });

  test('move inserts before the given position', () {
    final m = _model()
      ..lift(1)
      ..drop(3);
    expect(_sources(m), [2, 3, 1, 4]);
    m
      ..lift(4)
      ..drop(0);
    expect(_sources(m), [4, 2, 3, 1]);
    m
      ..lift(4)
      ..drop(4);
    expect(_sources(m), [2, 3, 1, 4]);
  });

  test('insert adds labelled pages after the selection', () {
    final m = _model()..toggle(2);
    m.insertFrom('Für Elise', 2);
    expect(m.pages, hasLength(6));
    expect(m.pages[2].placeholder(_l10n), 'Für Elise p.1');
    expect(m.pages[3].placeholder(_l10n), 'Für Elise p.2');
    expect(m.pages.first.placeholder(_l10n), isNull);
    m
      ..clearSelection()
      ..insertFrom('Scan.pdf', 1);
    expect(m.pages.last.placeholder(_l10n), 'Scan.pdf p.1');
  });

  test('dragging a selected page moves the whole selection, in order', () {
    final m = _model(8)
      ..toggle(7)
      ..toggle(2)
      ..toggle(4)
      ..lift(4);
    expect(
      [for (var p = 1; p <= 8; p++) m.isLifted(p)],
      [
        false, true, false, true, false, false, true, false, //
      ],
    );
    m.drop(5);
    expect(_sources(m), [1, 3, 5, 2, 4, 7, 6, 8]);
    expect(m.selected, {2, 4, 7});
    expect(m.dragging, isFalse);
  });

  test('dragging a page outside the selection moves only that page', () {
    final m = _model()
      ..toggle(1)
      ..toggle(2)
      ..lift(4)
      ..drop(0);
    expect(_sources(m), [4, 1, 2, 3]);
    expect(m.selected, {1, 2});
  });

  test('a drop that changes nothing, or outside, leaves nothing to undo', () {
    final m = _model()
      ..toggle(2)
      ..toggle(3);
    for (final at in [1, 2, 3, null]) {
      m
        ..lift(2)
        ..drop(at);
      expect(_sources(m), [1, 2, 3, 4]);
      expect(m.canUndo, isFalse);
      expect(m.dragging, isFalse);
    }
  });

  test('undo steps back through every kind of change', () {
    final m = _model()
      ..toggle(2)
      ..toggle(3)
      ..lift(2)
      ..drop(4)
      ..rotateSelected(1)
      ..duplicateSelected()
      ..insertFrom('Scan.pdf', 2)
      ..deleteSelected();
    expect(_sources(m), [1, 4, 2, 1, 2, 3]);
    expect(m.selectedCount, 0);

    m.undo();
    expect(_sources(m), [1, 4, 2, 2, 3, 1, 2, 3]);
    expect(m.selected, {2, 3});
    m.undo();
    expect(_sources(m), [1, 4, 2, 2, 3, 3]);
    m.undo();
    expect(_sources(m), [1, 4, 2, 3]);
    expect(m.pages.last.quarterTurns, 1);
    m.undo();
    expect(m.pages.last.quarterTurns, 0);
    expect(m.canUndo, isTrue);
    m.undo();
    expect(_sources(m), [1, 2, 3, 4]);
    expect(m.canUndo, isFalse);
    expect(m.changed, isFalse);
    m.undo();
    expect(_sources(m), [1, 2, 3, 4]);
  });

  test('an undo during a drag ends the drag', () {
    final m = _model()
      ..lift(4)
      ..drop(0)
      ..lift(1)
      ..undo()
      ..drop(4);
    expect(_sources(m), [1, 2, 3, 4]);
  });

  test('the last pages cannot be deleted', () {
    final m = _model()
      ..toggle(1)
      ..toggle(2)
      ..toggle(3);
    expect(m.canDelete, isTrue);
    m.toggle(4);
    expect(m.canDelete, isFalse);
    m.deleteSelected();
    expect(_sources(m), [1, 2, 3, 4]);
    expect(m.canUndo, isFalse);
  });
}
