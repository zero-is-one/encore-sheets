import '../../../core/models/score.dart';
import '../../reader/bookmarks/bookmark_index.dart' show bookmarksShown;
import '../../reader/marks/bookmark_items.dart';
import '../../reader/marks/score_marks.dart';
import '../ai_models.dart';
import '../ai_store.dart';
import 'backup_tools.dart';
import 'tool_kit.dart';

/// A score's bookmarks: reading them, adding some (a fake book's table of
/// contents, found with search_text or get_page_image), changing and
/// removing some.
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
          'score of its own (a piece inside a book, usable in setlists). '
          'fingerprint goes with the indexes when changing or removing '
          'some.',
      properties: {'score_id': Schema.scoreId},
      required: ['score_id'],
      readOnly: true,
      run: (args, _) => list(args.score('score_id', trashed: true)),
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
    McpTool(
      name: 'update_bookmarks',
      title: 'Update bookmarks',
      description:
          'Changes bookmarks of a score by their index in list_bookmarks, '
          'with its fingerprint (all in one call: indexes don\'t shift between them). Give only '
          'what changes. The score made from a bookmark (item_id) follows '
          'its title and pages; own_item true makes one, false moves it to '
          'the Trash. Needs a recent backup: see get_backup_status.',
      properties: {
        'score_id': Schema.scoreId,
        'fingerprint': Schema.fingerprint,
        'changes': {
          'type': 'array',
          'maxItems': maxBookmarks,
          'items': {
            'type': 'object',
            'properties': {
              'index': Schema.integer('From list_bookmarks', min: 0),
              'title': Schema.text,
              'first_page': Schema.integer('1-based', min: 1),
              'last_page': Schema.integer(
                '1-based; the same as first_page for one page',
                min: 1,
              ),
              'own_item': Schema.flag,
            },
            'required': ['index'],
          },
        },
        'skip_backup': Schema.skipBackup,
      },
      required: ['score_id', 'fingerprint', 'changes'],
      destructive: true,
      run: _update,
    ),
    const McpTool(
      name: 'remove_bookmarks',
      title: 'Remove bookmarks',
      description:
          'Removes bookmarks from a score by their index in '
          'list_bookmarks, with its fingerprint (all in one call: indexes don\'t shift between '
          'them). The scores made from removed bookmarks (item_id) go to '
          'the Trash. Needs a recent backup: see get_backup_status.',
      properties: {
        'score_id': Schema.scoreId,
        'fingerprint': Schema.fingerprint,
        'indexes': {
          'type': 'array',
          'items': {'type': 'integer', 'minimum': 0},
        },
        'skip_backup': Schema.skipBackup,
      },
      required: ['score_id', 'fingerprint', 'indexes'],
      destructive: true,
      run: _remove,
    ),
  ];

  static Map<String, Object?> list(Score s) {
    final sorted = _sorted(s);
    return {
      'score_id': s.id,
      'title': s.title,
      'pages': pagesOf(s),
      'fingerprint': _fingerprint(sorted),
      'bookmarks': [
        for (final (i, b) in sorted.indexed)
          {
            'index': i,
            'title': b.title,
            'first_page': b.start + 1,
            if (b.end != null && b.end != b.start) 'last_page': b.last + 1,
            if ((b.ownItem ? liveItemOf(b) : null) case final item?)
              'item_id': item.id,
          },
      ],
    };
  }

  /// The bookmarks on [s]'s pages as the tools number them: by first page,
  /// then title.
  static List<Bookmark> _sorted(Score s) =>
      bookmarksShown(ScoreMarks.of(s.id).bookmarks, pagesOf(s))..sort((a, b) {
        final c = a.start.compareTo(b.start);
        return c != 0 ? c : a.title.compareTo(b.title);
      });

  static String _fingerprint(List<Bookmark> sorted) => fingerprintOf([
    for (final b in sorted)
      [b.title, b.start, b.end, if (b.ownItem) liveItemOf(b)?.uid],
  ]);

  static Map<String, Object?> _add(Map<String, Object?> args, AiAssistant by) {
    final s = args.score('score_id');
    final raw = args['bookmarks'];
    if (raw is! List || raw.isEmpty) {
      throw ToolError('bookmarks must list at least one bookmark');
    }
    if (raw.length > maxBookmarks) {
      throw ToolError('At most $maxBookmarks bookmarks');
    }
    final pages = pagesOf(s);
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

  static Map<String, Object?> _update(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final s = args.score('score_id');
    final pages = pagesOf(s);
    final marks = ScoreMarks.of(s.id);
    final sorted = _sorted(s);
    args.checkFingerprint(_fingerprint(sorted), 'list_bookmarks');
    // Check everything first: a mistake anywhere changes nothing.
    final edits = args.each('changes', max: maxBookmarks, (m) {
      final i = m.integer('index', min: 0);
      if (i == null || i >= sorted.length) {
        throw ToolError(
          'No bookmark with index ${m['index']}: this score has '
          '${sorted.length}. Use list_bookmarks.',
        );
      }
      final b = sorted[i];
      final title = m.text('title');
      if (title != null && title.isEmpty) {
        throw ToolError('title can\'t be empty');
      }
      final first = m.integer('first_page', min: 1, max: pages) ?? b.start + 1;
      // One page stays one page; a range keeps its end.
      final last =
          m.integer('last_page', min: 1, max: pages) ??
          (b.last == b.start ? first : b.last + 1);
      if (last < first) {
        throw ToolError('last_page ($last) is before first_page ($first)');
      }
      final own = m['own_item'] == null ? hasOwnItem(b) : m.flag('own_item');
      if (own && s.isItem) {
        throw ToolError(
          'This score is itself a piece inside a book, so its bookmarks '
          'can\'t be scores of their own',
        );
      }
      return (
        bookmark: b,
        title: title ?? b.title,
        start: first - 1,
        end: last == first ? null : last - 1,
        own: own,
      );
    });
    if ({for (final e in edits) e.bookmark}.length < edits.length) {
      throw ToolError(
        'The same index is given twice: put everything to change about a '
        'bookmark in one change',
      );
    }
    BackupTools.guard(args, by);
    for (final e in edits) {
      e.bookmark
        ..title = e.title
        ..start = e.start
        ..end = e.end;
      if (e.own != hasOwnItem(e.bookmark)) {
        setOwnItem(e.bookmark, on: e.own);
      }
    }
    // Also brings the items made from them in line.
    marks.changed();
    AiStore.shared.report(by, AiActivityKind.bookmarksChanged, name: s.title);
    return {'changed': edits.length, ...list(s)};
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
    final sorted = _sorted(s);
    args.checkFingerprint(_fingerprint(sorted), 'list_bookmarks');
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
