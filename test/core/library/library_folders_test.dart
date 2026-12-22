import 'package:encore_sheets/core/models/setlist_folders.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/browse/setlist_tree.dart';
import 'package:flutter_test/flutter_test.dart';

/// The list as Manual order shows it, every folder open: names, each two
/// spaces in per folder, folders ending in "/".
List<String> _shown(Library lib) => [
  for (final (:node, :depth) in setlistTreeRows(
    lib.folderTree,
    byPlace(lib.folderPlaces),
  ))
    '${'  ' * depth}${node.name}${node is SetlistFolder ? '/' : ''}',
];

void main() {
  late Library lib;
  late Map<String, Setlist> made;

  Setlist add(String name, [String folder = '']) =>
      made[name] = lib.saveSetlist(
        Setlist(
          id: 'new',
          name: name,
          meta: '',
          scoreIds: const [],
          folder: folder,
        ),
      );
  String keyOf(String name) => SetlistNode.setlistKey(made[name]!.uid);

  setUp(() {
    lib = Library.shared = Library.sample();
    lib.deleteSetlists([for (final l in lib.setlists) l.id]);
    made = {};
    add('Smith', 'Weddings › 2027');
    add('Jones', 'Weddings');
    add('Advent', 'Church');
    add('Loose');
  });

  test('paths: names trimmed, moved and held', () {
    expect(cleanFolder(' A ›B › '), 'A › B');
    expect(folderParent('A › B'), 'A');
    expect(folderHolds('A', 'A › B'), isTrue);
    expect(folderHolds('A', 'Ab'), isFalse);
    expect(folderMoved('A › B › C', 'A › B', 'D'), 'D › C');
    expect(folderMoved('A › B', 'A', ''), 'B');
    expect(cleanFolderName(' a › b '), 'a b');
  });

  test('folders nest, first and A to Z until arranged', () {
    expect(_shown(lib), [
      'Church/',
      '  Advent',
      'Weddings/',
      '  2027/',
      '    Smith',
      '  Jones',
      'Loose',
    ]);
    expect(lib.folderTree.find('Weddings')!.count, 2);
  });

  test('a drop puts a setlist at its place; others follow', () {
    lib.moveSetlistTo(
      made['Loose']!.id,
      '',
      order: [
        keyOf('Loose'),
        SetlistNode.folderKey('Weddings'),
        SetlistNode.folderKey('Church'),
      ],
    );
    add('New');
    expect(_shown(lib).where((r) => !r.startsWith(' ')), [
      'Loose',
      'Weddings/',
      'Church/',
      'New',
    ]);
  });

  test('a folder stays when its last setlist leaves or is deleted', () {
    lib.moveSetlistTo(made['Advent']!.id, 'Weddings');
    expect(lib.folderTree.find('Church')!.count, 0);
    lib.deleteSetlists([made['Smith']!.id]);
    expect(lib.folderTree.find('Weddings › 2027')!.count, 0);
  });

  test('moving a folder takes what is in it; never into itself', () {
    expect(lib.moveSetlistFolder('Weddings', 'Weddings › 2027'), isFalse);
    expect(lib.moveSetlistFolder('Weddings', 'Church'), isTrue);
    expect(
      lib.setlistById(made['Smith']!.id)!.folder,
      'Church › Weddings › 2027',
    );
    expect(lib.folderTree.find('Weddings'), isNull);
  });

  test('names beside each other differ, whatever their capitals', () {
    expect(lib.addSetlistFolder('', 'church'), isNull);
    expect(lib.renameSetlistFolder('Church', 'weddings'), isFalse);
    expect(lib.renameSetlistFolder('Church', 'CHURCH'), isTrue);
    expect(lib.addSetlistFolder('Weddings', 'Church'), 'Weddings › Church');
    expect(add('More', 'weddings › 2027').folder, 'Weddings › 2027');
  });

  test('renaming keeps the place', () {
    lib.moveSetlistFolder(
      'Weddings',
      '',
      order: [
        SetlistNode.folderKey('Weddings'),
        SetlistNode.folderKey('Church'),
        keyOf('Loose'),
      ],
    );
    lib.renameSetlistFolder('Weddings', 'Zoo');
    expect(_shown(lib).first, 'Zoo/');
    // A new folder goes after the other folders.
    lib.addSetlistFolder('', 'Aria');
    expect(_shown(lib).where((r) => !r.startsWith(' ')), [
      'Zoo/',
      'Church/',
      'Aria/',
      'Loose',
    ]);
  });

  test('deleting a folder moves its things up; Undo puts them back', () {
    lib.addSetlistFolder('Weddings', 'Empty');
    final before = _shown(lib);
    final undo = lib.deleteSetlistFolder('Weddings');
    expect(lib.setlistById(made['Jones']!.id)!.folder, '');
    expect(lib.setlistById(made['Smith']!.id)!.folder, '2027');
    expect(lib.folderTree.find('Empty'), isNotNull);
    expect(lib.folderTree.find('Weddings'), isNull);
    undo();
    expect(_shown(lib), before);
  });

  test('Undo of a deleted folder keeps what was done since', () {
    final undo = lib.deleteSetlistFolder('Weddings');
    lib.addSetlistFolder('', 'Concerts');
    lib.moveSetlistTo(made['Jones']!.id, 'Church');
    undo();
    expect(lib.folderTree.find('Concerts'), isNotNull);
    expect(lib.setlistById(made['Jones']!.id)!.folder, 'Church');
    expect(lib.setlistById(made['Smith']!.id)!.folder, 'Weddings › 2027');
  });

  test('a setlist moved to a library goes in its folder of that name', () {
    final here = lib.libraries.first.uid;
    final choir = lib.addLibrary('Choir');
    lib.switchLibrary(choir.uid);
    lib.addSetlistFolder('', 'CHURCH');
    lib.switchLibrary(here);
    lib.moveSetlistToLibrary(made['Advent']!.id, choir.uid);
    expect(lib.setlistById(made['Advent']!.id)!.folder, 'CHURCH');
  });

  test('arranging leaves the setlists and library undated', () {
    final smith = lib.setlistById(made['Jones']!.id)!;
    final library = lib.libraries.first.updatedAt;
    lib.moveSetlistTo(
      smith.id,
      'Weddings',
      order: [keyOf('Jones'), SetlistNode.folderKey('Weddings › 2027')],
    );
    expect(lib.setlistById(smith.id)!.updatedAt, smith.updatedAt);
    expect(lib.libraries.first.updatedAt, library);
    expect(lib.libraries.first.folders.updatedAt, isNotNull);
  });

  test('a folder stays when its last setlist moves to another library', () {
    final here = lib.libraries.first.uid;
    final choir = lib.addLibrary('Choir');
    lib.switchLibrary(here);
    lib.moveSetlistToLibrary(made['Advent']!.id, here);
    expect(lib.libraryByUid(here)!.folders.kept, isEmpty);
    lib.moveSetlistToLibrary(made['Advent']!.id, choir.uid);
    expect(lib.folderTree.find('Church')?.children, isEmpty);
    lib.switchLibrary(choir.uid);
    expect(lib.folderTree.find('Church')?.children, hasLength(1));
  });

  test('one library\'s folders stay out of another\'s', () {
    lib.addLibrary('Choir');
    expect(lib.folderTree.children, isEmpty);
    lib.addSetlistFolder('', 'Concerts');
    lib.switchLibrary(lib.libraries.first.uid);
    expect(lib.folderTree.find('Concerts'), isNull);
    lib.switchLibrary('');
    expect(lib.folderTree.find('Concerts'), isNotNull);
  });
}
