import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/music_library.dart';
import 'package:encore_sheets/features/sync/library_merge.dart';
import 'package:encore_sheets/features/sync/sync_library.dart';
import 'package:flutter_test/flutter_test.dart';

SyncManifest _manifest(Library lib) =>
    manifestOf(lib, marks: (_) => const {}, pdf: (_) => 'hash');

void main() {
  test('libraries sync to a device that has none', () {
    final here = Library.sample();
    final band = here.addLibrary('Band');
    final there = Library.sample();
    final plan = mergeLibraries(_manifest(there), _manifest(here));
    expect(plan.applyLibraries.map((i) => i.uid), [band.uid]);
    applyPlan(plan, there, pdfFile: (_, _) => null, marks: (_, _) {});
    expect(there.libraries.map((l) => l.uid), [
      MusicLibrary.starterUid,
      band.uid,
    ]);
    // Synced, not switched to: the other device keeps showing what it was.
    expect(there.current, '');
  });

  test('a deleted library is deleted on the other device', () {
    final here = Library.sample();
    final band = here.addLibrary('Band');
    final there = Library.sample()
      ..putSyncedLibrary(here.libraryByUid(band.uid)!)
      ..switchLibrary(band.uid);
    here.deleteLibrary(band.uid);
    final plan = mergeLibraries(_manifest(there), _manifest(here));
    expect(plan.deleteLibraries.map((i) => i.uid), [band.uid]);
    applyPlan(plan, there, pdfFile: (_, _) => null, marks: (_, _) {});
    expect(there.libraries.map((l) => l.uid), [MusicLibrary.starterUid]);
    expect(there.current, '');
  });

  test('a manifest from before libraries keeps this side\'s', () {
    final here = Library.sample()..addLibrary('Band');
    final old = SyncManifest.fromJson({
      'scores': <String, Object?>{},
      'setlists': <String, Object?>{},
    });
    final plan = mergeLibraries(_manifest(here), old);
    expect(plan.merged.libraries.length, 2);
    expect(plan.deleteLibraries, isEmpty);
  });
}
