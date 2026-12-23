import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/ai/ai_models.dart';
import 'package:encore_sheets/features/ai/ai_store.dart';
import 'package:encore_sheets/features/ai/tools/bookmark_tools.dart';
import 'package:encore_sheets/features/ai/tools/tool_kit.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a bookmark that became a score since it was listed is not '
      'removed', () async {
    Library.shared = Library.sample();
    AiStore.shared = AiStore();
    ScoreMarks.clearCache();
    final book = Library.shared.scores.firstWhere((s) => !s.isItem);
    final b = Bookmark(title: 'Coda', start: 0, color: const Color(0xFF111111));
    final marks = ScoreMarks.of(book.id);
    marks.bookmarks
      ..clear()
      ..add(b);
    marks.changed();
    final listed = BookmarkTools.list(book)['fingerprint'];
    b.ownItem = true;
    marks.changed();
    await expectLater(
      () async =>
          BookmarkTools.all.firstWhere((t) => t.name == 'remove_bookmarks').run(
            {
              'score_id': book.id,
              'fingerprint': listed,
              'indexes': [0],
              'skip_backup': true,
            },
            AiAssistant(
              name: 'Claude',
              token: 'token',
              connectedAt: DateTime(2026),
            ),
          ),
      throwsA(isA<ToolError>()),
    );
    expect(marks.bookmarks, [b]);
    final item = Library.shared.scoreByUid(b.item)!;
    expect(Library.shared.isTrashed(item.id), isFalse);
  });
}
