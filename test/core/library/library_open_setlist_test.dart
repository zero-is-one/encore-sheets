import 'package:encore_sheets/core/library/library.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => Library.shared = Library.sample());

  test('opening a score outside the setlist closes it', () {
    final lib = Library.shared = Library.sample();
    final l = lib.setlists.first;
    lib.play(l.id, 1);
    expect(lib.setlistById(l.id)!.active, isTrue);

    lib.closeSetlist();
    expect(lib.activeSetlistId, isNull);
    expect(lib.setlists.any((s) => s.active), isFalse);
  });
}
