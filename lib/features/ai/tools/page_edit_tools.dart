import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/library/library.dart';
import '../../../core/library/pdf_pages.dart';
import '../../../core/models/score.dart';
import '../../../core/widgets/score_document.dart';
import '../../import/paper/paper.dart';
import '../../import/paper/paper_pdf.dart';
import '../../import/templates.dart';
import '../../pages/page_editor_actions.dart';
import '../../reader/annotation/annotation_session.dart';
import '../../reader/marks/page_analysis.dart';
import '../../reader/marks/score_marks.dart';
import '../ai_models.dart';
import '../ai_store.dart';
import 'backup_tools.dart';
import 'tool_kit.dart';

/// Changing a score's pages: which ones it has, in what order and which way
/// up (its PDF is rewritten, and the score as it was kept in the Trash), and
/// how they're cropped (only how they show).
abstract final class PageEditTools {
  static const maxRuns = 1000;
  static const maxPages = 3000;

  /// How far a page can be straightened, in degrees, as in Crop.
  static const maxStraighten = 10.0;

  /// The least of a page a crop leaves, across and down.
  static const minCrop = 0.1;

  static final all = [
    McpTool(
      name: 'edit_pages',
      title: 'Edit pages',
      description:
          'Rewrites a score\'s PDF with the pages listed, in that order: '
          'leave pages out to delete them, list them elsewhere to move '
          'them, or twice to copy them. Each entry is a run of pages '
          '(first_page to last_page, of this score or of from_score_id), '
          'turned clockwise by rotate, or a number of blank pages of music '
          'paper. Example, swapping the first two pages of five: '
          '[{"first_page":2},{"first_page":1},{"first_page":3,'
          '"last_page":5}]. Markings and bookmarks follow their pages; '
          'those on deleted pages go with them. The score as it was is '
          'kept in the Trash, where the user can restore it. Say what will '
          'change first. Needs a recent backup: see get_backup_status.',
      properties: {
        'score_id': Schema.scoreId,
        'pages': {
          'type': 'array',
          'maxItems': maxRuns,
          'items': {
            'type': 'object',
            'properties': {
              'first_page': Schema.integer('1-based', min: 1),
              'last_page': Schema.integer('1-based; omit for one', min: 1),
              'from_score_id': Schema.integer('Another score to copy from'),
              'rotate': {
                'type': 'integer',
                'enum': [0, 90, 180, 270],
              },
              'blank': Schema.integer('Blank pages', min: 1, max: 100),
              'paper': {
                'type': 'string',
                'enum': [for (final t in ScoreTemplate.values) t.name],
                'description': 'For blank pages; default staff',
              },
            },
          },
        },
        'skip_backup': Schema.skipBackup,
      },
      required: ['score_id', 'pages'],
      destructive: true,
      run: _edit,
    ),
    McpTool(
      name: 'crop_pages',
      title: 'Crop pages',
      description:
          'Sets how much of each page shows; the PDF stays whole. mode: '
          '"auto" fits each page to what\'s printed on it, "box" keeps the '
          'part between left, top, right and bottom (fractions of the '
          'page), "reset" shows the whole page. straighten turns a crooked '
          'scan clockwise by up to $maxStraighten degrees. All pages unless '
          'first_page (and last_page) are given. Needs a recent backup: see '
          'get_backup_status.',
      properties: {
        'score_id': Schema.scoreId,
        'mode': {
          'type': 'string',
          'enum': ['auto', 'box', 'reset'],
        },
        'first_page': Schema.integer('1-based', min: 1),
        'last_page': Schema.integer('1-based', min: 1),
        for (final side in ['left', 'top', 'right', 'bottom'])
          side: {'type': 'number', 'minimum': 0, 'maximum': 1},
        'straighten': {
          'type': 'number',
          'minimum': -maxStraighten,
          'maximum': maxStraighten,
        },
        'skip_backup': Schema.skipBackup,
      },
      required: ['score_id', 'mode'],
      destructive: true,
      run: _crop,
    ),
  ];

  static void _checkPdf(Score s) {
    if (Library.isMissing(s)) {
      throw ToolError('The PDF of "${s.title}" is missing from the library');
    }
  }

  static Future<Map<String, Object?>> _edit(
    Map<String, Object?> args,
    AiAssistant by,
  ) async {
    final s = args.score('score_id');
    if (s.isItem) {
      final book = Library.shared.parentOf(s);
      throw ToolError(
        '"${s.title}" is a piece inside a book and has no pages of its own.'
        '${book == null ? '' : ' Edit the book: "${book.title}", id ${book.id}.'}',
      );
    }
    _checkPdf(s);
    final blanks = <String, ({ScoreTemplate paper, int pages})>{};
    final picks = args
        .each('pages', max: maxRuns, (m) => _run(s, m, blanks))
        .expand((run) => run)
        .toList();
    if (picks.length > maxPages) throw ToolError('At most $maxPages pages');
    final same = picks.indexed.every(
      (e) => e.$2 == (source: 'self', page: e.$1 + 1, quarterTurns: 0),
    );
    if (same && picks.length == s.pages) {
      throw ToolError('Those are its pages as they are: nothing to change');
    }
    BackupTools.guard(args, by);
    if (!pagesInHand.add(s.id)) {
      throw ToolError(
        'The pages of "${s.title}" are being edited in the app. Try again '
        'when that\'s done.',
      );
    }
    try {
      await rewritePages(
        s,
        picks,
        // As they were numbered; making the paper takes a moment.
        revision: Library.revisionOf(s.id),
        sources: versionsOf(picks),
        files: {
          for (final MapEntry(:key, :value) in blanks.entries)
            key: await paperPdf(BuiltInPaper(value.paper), value.pages),
        },
      );
    } on Object catch (e) {
      debugPrint('Editing the pages of score ${s.id} failed: $e');
      throw ToolError('The pages of "${s.title}" couldn\'t be rewritten');
    } finally {
      pagesInHand.remove(s.id);
    }
    AnnotationSession.inkEditedElsewhere(s.id);
    AiStore.shared.report(by, AiActivityKind.pagesChanged, name: s.title);
    return {
      'score_id': s.id,
      'pages_before': s.pages,
      'pages': Library.shared.byId(s.id).pages,
      'kept':
          'The score as it was is in Tools › Trash, where the user can '
          'restore it.',
    };
  }

  /// The pages one entry of edit_pages stands for. Blank ones are noted in
  /// [blanks], by the source their picks name.
  static List<PagePick> _run(
    Score self,
    Map<String, Object?> m,
    Map<String, ({ScoreTemplate paper, int pages})> blanks,
  ) {
    if (m.integer('blank', min: 1, max: 100) case final count?) {
      if (m['first_page'] != null) {
        throw ToolError('Give blank or first_page, not both');
      }
      final name = m.text('paper') ?? ScoreTemplate.staff.name;
      final paper = ScoreTemplate.values.asNameMap()[name];
      if (paper == null) throw ToolError('No paper "$name"');
      final key = 'blank:${blanks.length}';
      blanks[key] = (paper: paper, pages: count);
      return [
        for (var p = 1; p <= count; p++)
          (source: key, page: p, quarterTurns: 0),
      ];
    }
    final from = m['from_score_id'] == null ? self : m.score('from_score_id');
    _checkPdf(from);
    final pages = pagesOf(from);
    final first = m.integer('first_page', min: 1, max: pages);
    if (first == null) throw ToolError('Give first_page or blank');
    final last = m.integer('last_page', min: first, max: pages) ?? first;
    final rotate = m.integer('rotate') ?? 0;
    if (rotate % 90 != 0) throw ToolError('rotate must be 0, 90, 180 or 270');
    return [
      for (var p = first; p <= last; p++)
        (
          source: from.id == self.id ? 'self' : 'score:${from.id}',
          page: p,
          quarterTurns: rotate ~/ 90 % 4,
        ),
    ];
  }

  static Future<Map<String, Object?>> _crop(
    Map<String, Object?> args,
    AiAssistant by,
  ) async {
    final s = args.score('score_id');
    final pages = pagesOf(s);
    final first = args.integer('first_page', min: 1, max: pages);
    final last =
        args.integer('last_page', min: first ?? 1, max: pages) ??
        first ??
        pages;
    final chosen = [for (var p = (first ?? 1) - 1; p < last; p++) p];
    final mode = args.requiredText('mode');
    final angle = args.number(
      'straighten',
      min: -maxStraighten,
      max: maxStraighten,
    );
    final box = switch (mode) {
      'box' => _box(args),
      'auto' || 'reset' => null,
      _ => throw ToolError('mode must be auto, box or reset'),
    };
    if (mode == 'auto') _checkPdf(s);
    BackupTools.guard(args, by);
    final version = documentVersion(s);
    final fitted = mode == 'auto'
        ? await _printed(s, chosen)
        : const <int, Rect>{};
    // Measuring takes a while: the pages may be others by now.
    final now = Library.shared.tryById(s.id);
    if (now == null ||
        Library.shared.isTrashed(s.id) ||
        documentVersion(now) != version) {
      throw ToolError(
        'The pages of "${s.title}" changed meanwhile, so nothing was '
        'cropped. Look at them again, then try once more.',
      );
    }
    final marks = ScoreMarks.of(s.id);
    const whole = Rect.fromLTRB(0, 0, 1, 1);
    for (final p in chosen) {
      final rect = box ?? fitted[p] ?? whole;
      if (rect == whole) {
        marks.crops.remove(p);
      } else {
        marks.crops[p] = rect;
      }
      // Left as it is unless given; a reset page is upright again.
      final a = angle ?? (mode == 'reset' ? 0.0 : marks.angles[p] ?? 0);
      if (a == 0) {
        marks.angles.remove(p);
      } else {
        marks.angles[p] = a;
      }
    }
    marks.changed();
    AiStore.shared.report(by, AiActivityKind.pagesChanged, name: s.title);
    double round(double v) => (v * 1000).roundToDouble() / 1000;
    return {
      'score_id': s.id,
      'pages': [
        for (final p in chosen)
          {
            'page': p + 1,
            if (marks.crops[p] case final r?) ...{
              'left': round(r.left),
              'top': round(r.top),
              'right': round(r.right),
              'bottom': round(r.bottom),
            } else
              'whole': true,
            'straighten': ?marks.angles[p],
          },
      ],
    };
  }

  static Rect _box(Map<String, Object?> args) {
    double side(String key) =>
        args.number(key, min: 0, max: 1) ??
        (throw ToolError('$key is required for a box'));
    final r = Rect.fromLTRB(
      side('left'),
      side('top'),
      side('right'),
      side('bottom'),
    );
    if (r.width < minCrop || r.height < minCrop) {
      throw ToolError(
        'The box must be at least $minCrop of the page wide and high',
      );
    }
    return r;
  }

  /// The printed part of each of [pages] (0-based) of [s].
  static Future<Map<int, Rect>> _printed(Score s, List<int> pages) async {
    try {
      return await Pdfrx.runAsBackgroundWork(() async {
        final doc = await openScoreDocument(s);
        try {
          return {
            for (final p in pages)
              if (p < doc.pages.length) p: await contentBounds(doc.pages[p]),
          };
        } finally {
          await doc.dispose();
        }
      });
    } on Object catch (e) {
      debugPrint('Fitting the crop of score ${s.id} failed: $e');
      throw ToolError('The pages of "${s.title}" couldn\'t be read');
    }
  }
}
