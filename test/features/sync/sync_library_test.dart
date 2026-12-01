import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/sync/library_merge.dart';
import 'package:encore_sheets/features/sync/sync_library.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => Library.shared = Library.sample());

  test('an item syncs without a PDF, and arrives without one', () {
    final lib = Library.shared;
    final book = lib.scores.first;
    final item = lib.addItem(book, title: 'Misty', from: 2, to: 3);
    final m = manifestOf(lib, marks: (_) => const {}, pdf: (_) => 'hash');
    expect(m.scores[item.uid]!.pdf, isNull);
    expect(m.scores[book.uid]!.pdf, 'hash');

    // A library that has the book but not the item takes the item.
    lib.trashScores([item.id]);
    lib.emptyTrash();
    final plan = MergePlan()..applyScores.add(m.scores[item.uid]!);
    final changed = applyPlan(
      plan,
      lib,
      pdfFile: (_, _) => null,
      marks: (_, _) {},
    );
    expect(changed, 1);
    final back = lib.scoreByUid(item.uid)!;
    expect((back.parent, back.from, back.to), (book.uid, 2, 3));
  });
}
