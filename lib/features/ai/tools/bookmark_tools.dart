import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../../reader/marks/score_marks.dart';
import '../ai_models.dart';
import '../ai_store.dart';
import 'backup_tools.dart';
import 'tool_kit.dart';

/// A score's bookmarks: reading them, adding some (a fake book's table of
/// contents, found with search_text or get_page_image), and removing some.
/// A bookmark with own_item on is also a score of its own in the library
/// (see `syncBookmarkItems`), so the songs in a book can go in setlists.
abstract final class BookmarkTools {
  static const maxBookmarks = 1000;

  static final all = [
    McpTool(
      name: 'list_bookmarks',
      title: 'List bookmarks',
      description:
          'The bookmarks of one score, in page order: index, title, first '
          'and last page (1-based), and item_id when the bookmark is also a '
          'score of its own (a piece inside a book, usable in setlists).',
      properties: {'score_id': Schema.scoreId},
      required: ['score_id'],
      readOnly: true,
      run: (args, _) => list(args.score('score_id')),
    ),
    McpTool(
      name: 'add_bookmarks',
      title: 'Add bookmarks',
      description:
          'Adds bookmarks to a score, for example a fake book\'s table of '
          'contents. Pages are 1-based, as the reader numbers them. '
          'own_item also makes the bookmark\'s pages a score of its own '
          '(title from the bookmark; composer, genre and tags from the '
          'book) that shows in the library and can go in setlists; use it '
          'for a book of separate pieces and give last_page. A bookmark '
          'with the same title and first page as one already there is '
          'skipped.',
      properties: {
        'score_id': Schema.scoreId,
        'bookmarks': {
          'type': 'array',
          'maxItems': maxBookmarks,
          'items': {
            'type': 'object',
            'properties': {
              'title': Schema.text,
              'first_page': Schema.integer('1-based', min: 1),
              'last_page': Schema.integer('1-based; omit for one page', min: 1),
              'own_item': Schema.flag,
            },
            'required': ['title', 'first_page'],
          },
        },
      },
      required: ['score_id', 'bookmarks'],
      run: _add,
    ),
    const McpTool(
      name: 'remove_bookmarks',
      title: 'Remove bookmarks',
      description:
          'Removes bookmarks from a score by their index in '
          'list_bookmarks (all in one call: indexes don\'t shift between '
          'them). The scores made from removed bookmarks (item_id) go to '
          'the Trash. Needs a recent backup: see get_backup_status.',
      properties: {
        'score_id': Schema.scoreId,
        'indexes': {
          'type': 'array',
          'items': {'type': 'integer', 'minimum': 0},
        },
        'skip_backup': Schema.skipBackup,
      },
      required: ['score_id', 'indexes'],
      destructive: true,
      run: _remove,
    ),
  ];

  static Map<String, Object?> list(Score s) {
    final marks = ScoreMarks.of(s.id);
    final library = Library.shared;
    return {
      'score_id': s.id,
      'title': s.title,
      'pages': _pageCount(s),
      'bookmarks': [
        for (final (i, b) in _sorted(marks).indexed)
          {
            'index': i,
            'title': b.title,
            'first_page': b.start + 1,
            if (b.end != null && b.end != b.start) 'last_page': b.last + 1,
            if ((b.ownItem ? library.scoreByUid(b.item) : null)
                case final item?)
              'item_id': item.id,
          },
      ],
    };
  }

  /// [s]'s pages: its own, or for a piece inside a book, the book's pages
  /// it shows.
  static int _pageCount(Score s) => s.isItem ? s.to - s.from + 1 : s.pages;

  /// [marks]' bookmarks as the tools number them: by first page, then
  /// title.
  static List<Bookmark> _sorted(ScoreMarks marks) =>
      [...marks.bookmarks]..sort((a, b) {
        final c = a.start.compareTo(b.start);
        return c != 0 ? c : a.title.compareTo(b.title);
      });

  static Map<String, Object?> _add(Map<String, Object?> args, AiAssistant by) {
    final s = args.score('score_id');
    final raw = args['bookmarks'];
    if (raw is! List || raw.isEmpty) {
      throw ToolError('bookmarks must list at least one bookmark');
    }
    if (raw.length > maxBookmarks) {
      throw ToolError('At most $maxBookmarks bookmarks');
    }
    final pages = _pageCount(s);
    final marks = ScoreMarks.of(s.id);
    final added = <Bookmark>[];
    var skipped = 0;
    for (final (i, r) in raw.indexed) {
      if (r is! Map) throw ToolError('bookmarks[$i] must be an object');
      final m = r.cast<String, Object?>();
      try {
        final title = m.requiredText('title');
        final first = m.integer('first_page', min: 1, max: pages);
        if (first == null) throw ToolError('first_page is required');
        final last = m.integer('last_page', min: first, max: pages);
        final own = m.flag('own_item');
        if (own && s.isItem) {
          throw ToolError(
            'This score is itself a piece inside a book, so its bookmarks '
            'can\'t be scores of their own',
          );
        }
        final same = [
          ...marks.bookmarks,
          ...added,
        ].any((b) => b.start == first - 1 && b.title == title);
        if (same) {
          skipped++;
          continue;
        }
        added.add(
          Bookmark(
            title: title,
            start: first - 1,
            end: last == null || last == first ? null : last - 1,
            color:
                markColors[(marks.bookmarks.length + added.length) %
                    markColors.length],
            ownItem: own,
          ),
        );
      } on ToolError catch (e) {
        throw ToolError('bookmarks[$i]: ${e.message}');
      }
    }
    if (added.isNotEmpty) {
      marks.bookmarks.addAll(added);
      marks.changed();
      AiStore.shared.report(by, AiActivityKind.bookmarksChanged, name: s.title);
    }
    return {'added': added.length, 'skipped': skipped, ...list(s)};
  }

  static Map<String, Object?> _remove(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final s = args.score('score_id');
    final raw = args['indexes'];
    if (raw is! List || raw.isEmpty) {
      throw ToolError('indexes must list at least one bookmark');
    }
    final marks = ScoreMarks.of(s.id);
    final sorted = _sorted(marks);
    final gone = <Bookmark>{};
    for (final r in raw) {
      final i = r is num ? r.toInt() : int.tryParse('$r');
      if (i == null || i < 0 || i >= sorted.length) {
        throw ToolError(
          'No bookmark with index $r: this score has ${sorted.length}. '
          'Use list_bookmarks.',
        );
      }
      gone.add(sorted[i]);
    }
    BackupTools.guard(args, by);
    marks.bookmarks.removeWhere(gone.contains);
    // Also sends the removed bookmarks' items to the Trash.
    marks.changed();
    AiStore.shared.report(by, AiActivityKind.bookmarksChanged, name: s.title);
    return {'removed': gone.length, ...list(s)};
  }
}
