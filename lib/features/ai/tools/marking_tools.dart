import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../../core/models/score.dart';
import '../../../core/pdf/page_shape.dart';
import '../../../core/values/value_match.dart';
import '../../pages/turn_marks.dart';
import '../../reader/annotation/annotation_session.dart';
import '../../reader/annotation/ink/ink_json.dart';
import '../../reader/annotation/ink/ink_model.dart';
import '../../reader/annotation/layers/score_layers.dart';
import '../../reader/annotation/stamps/stamps.dart';
import '../ai_models.dart';
import '../ai_store.dart';
import 'backup_tools.dart';
import 'layer_tools.dart';
import 'marking_json.dart';
import 'tool_kit.dart';

/// The user's markings on a score's pages: reading, adding, changing and
/// removing pen and highlighter strokes, shapes, text and stamps. What an
/// assistant adds goes on a layer with its name unless it's told another,
/// so the user can hide or delete it in one go. Each page changed is a step
/// Undo takes back.
abstract final class MarkingTools {
  static const maxMarkings = 500;

  static final _layer = Schema.string(
    'Layer name: one this score has, or a new one to make on it',
  );

  static final all = [
    McpTool(
      name: 'list_markings',
      title: 'List markings',
      description:
          'What the user marked on a score. Without page: its layers and '
          'how many markings each page has. With page: every marking there '
          'by index, with its type (pen, highlighter, text, stamp; shapes '
          'are pen strokes), layer, color, size and box (fractions of the '
          'page, 0–1 from the top left). include_points adds the points of '
          'strokes. fingerprint goes with the indexes when changing or '
          'removing some. To see them drawn, use get_page_image with markings.',
      properties: {
        'score_id': Schema.scoreId,
        'page': Schema.integer('1-based', min: 1),
        'include_points': Schema.flag,
      },
      required: ['score_id'],
      readOnly: true,
      run: (args, _) => _list(args),
    ),
    McpTool(
      name: 'search_stamps',
      title: 'Search stamps',
      description:
          'Finds stamps to put on a page (dynamics, accidentals, bowings, '
          'fingerings, rehearsal letters, and the user\'s own) by their '
          'name: "mezzo forte", "down bow", "flat".',
      properties: {'query': Schema.string('Words in its name')},
      required: ['query'],
      readOnly: true,
      run: (args, _) {
        final found = searchStamps(args.requiredText('query'));
        return {
          'total': found.length,
          'stamps': [
            for (final s in found.take(50))
              {'stamp_id': s.id, 'name': stampLabel(s)},
          ],
        };
      },
    ),
    McpTool(
      name: 'add_markings',
      title: 'Add markings',
      description:
          'Marks up pages of a score. text: at is its top left. stamp: at '
          'is its middle. shape: drawn from at to to. pen and highlighter: '
          'a line through points. Places are fractions of the page as '
          'get_page_image shows it, from the top left. Look at the page '
          'first, and check the result with get_page_image and markings. '
          'They go on layer; without one, on a layer of this score with '
          'your name, so the user can hide or delete them together.',
      properties: {
        'score_id': Schema.scoreId,
        'layer': _layer,
        'markings': {
          'type': 'array',
          'maxItems': maxMarkings,
          'items': MarkingJson.schema,
        },
      },
      required: ['score_id', 'markings'],
      run: _add,
    ),
    McpTool(
      name: 'update_markings',
      title: 'Update markings',
      description:
          'Changes markings on one page by their index in list_markings, '
          'with its fingerprint. '
          'Give only what changes. move_by moves it by fractions of the '
          'page ([0.1, 0] is right by a tenth). text only for text. Needs a '
          'recent backup: see get_backup_status.',
      properties: {
        'score_id': Schema.scoreId,
        'page': Schema.integer('1-based', min: 1),
        'fingerprint': Schema.fingerprint,
        'changes': {
          'type': 'array',
          'maxItems': maxMarkings,
          'items': {
            'type': 'object',
            'properties': {
              'index': Schema.integer('From list_markings', min: 0),
              'move_by': {
                'type': 'array',
                'items': {'type': 'number', 'minimum': -1, 'maximum': 1},
                'minItems': 2,
                'maxItems': 2,
              },
              'text': Schema.text,
              'color': MarkingJson.color,
              'size': MarkingJson.size,
              'opacity': MarkingJson.opacity,
              'layer': _layer,
            },
            'required': ['index'],
          },
        },
        'skip_backup': Schema.skipBackup,
      },
      required: ['score_id', 'page', 'fingerprint', 'changes'],
      destructive: true,
      run: _update,
    ),
    const McpTool(
      name: 'remove_markings',
      title: 'Remove markings',
      description:
          'Removes markings from one page by their index in list_markings, '
          'with its fingerprint (all in one call: indexes don\'t shift between them). Needs a '
          'recent backup: see get_backup_status.',
      properties: {
        'score_id': Schema.scoreId,
        'page': {'type': 'integer', 'minimum': 1, 'description': '1-based'},
        'fingerprint': Schema.fingerprint,
        'indexes': {
          'type': 'array',
          'items': {'type': 'integer', 'minimum': 0},
        },
        'skip_backup': Schema.skipBackup,
      },
      required: ['score_id', 'page', 'fingerprint', 'indexes'],
      destructive: true,
      run: _remove,
    ),
  ];

  /// Each page's width over height (by 0-based page): as the reader
  /// measured them, else from the PDF. Letter when that can't be read.
  static Future<double Function(int page)> _aspects(Score s) async {
    if (ScoreInk.of(s.id).aspectOf case final known?) return known;
    try {
      final pages = await pageAspects(s);
      return (int p) => p < pages.length ? pages[p] : letterAspect;
    } on Object catch (e) {
      debugPrint('Page shapes of score ${s.id} unknown: $e');
      return (_) => letterAspect;
    }
  }

  static int _page(Map<String, Object?> args, Score s) {
    final page = args.integer('page', min: 1, max: pagesOf(s));
    if (page == null) throw ToolError('page is required');
    return page - 1;
  }

  static Future<Map<String, Object?>> _list(Map<String, Object?> args) async {
    final s = args.score('score_id', trashed: true);
    if (args['page'] == null) return _summary(s);
    final page = _page(args, s);
    return _onPage(
      s,
      page,
      await _aspects(s),
      points: args.flag('include_points'),
    );
  }

  static Map<String, Object?> _summary(Score s) {
    final ink = ScoreInk.of(s.id);
    final ids = {for (final l in ink.layers) l.id};
    // A piece made shorter keeps the ink of the pages it no longer shows.
    final shown = pagesOf(s);
    return {
      'score_id': s.id,
      'title': s.title,
      'layers': LayerTools.describe(ink),
      'pages': [
        for (final p in ink.pages.keys.where((p) => p < shown).toList()..sort())
          if (ink.on(p).where((i) => ids.contains(i.layer)).length case final n
              when n > 0)
            {'page': p + 1, 'markings': n},
      ],
    };
  }

  static Map<String, Object?> _onPage(
    Score s,
    int page,
    double Function(int page) aspects, {
    bool points = false,
  }) {
    final ink = ScoreInk.of(s.id);
    final layers = {for (final l in ink.layers) l.id: l};
    return {
      'score_id': s.id,
      'page': page + 1,
      'fingerprint': _fingerprint(ink, page),
      'markings': [
        for (final (n, i) in ink.on(page).indexed)
          // Ink on a deleted layer is kept for its undo only.
          if (layers[i.layer] case final l?)
            MarkingJson.describe(i, n, l, aspects(page), points: points),
      ],
    };
  }

  static String _fingerprint(ScoreInk ink, int page) =>
      fingerprintOf(inkToJson({page: ink.on(page)}));

  /// The layer of [ink] called [name], made on this score when there's
  /// none.
  static AnnotationLayer _layerNamed(ScoreInk ink, String name) {
    final had = ink.layers.where((l) => sameValue(l.name, name)).firstOrNull;
    if (had != null) return had;
    final made = AnnotationLayer(name);
    // Saved with the ink that goes on it.
    ink.addOwnLayer(made);
    return made;
  }

  static String? _layerName(Map<String, Object?> m) {
    final name = m.text('layer');
    if (name == null || name.isEmpty) return null;
    if (name.length > 60) throw ToolError('layer is too long a name');
    return name;
  }

  static void _done(Score s, AiAssistant by) {
    AnnotationSession.inkEditedElsewhere(s.id);
    AiStore.shared.report(by, AiActivityKind.markingsChanged, name: s.title);
  }

  static Future<Map<String, Object?>> _add(
    Map<String, Object?> args,
    AiAssistant by,
  ) async {
    final s = args.score('score_id');
    final layerName = _layerName(args) ?? by.name;
    final aspects = await _aspects(s);
    // Check everything first: a mistake anywhere adds nothing.
    final made = args.each('markings', max: maxMarkings, (m) {
      final page = _page(m, s);
      return (page: page, items: MarkingJson.make(m, 0, aspects(page)));
    });
    final ink = ScoreInk.of(s.id);
    final layer = _layerNamed(ink, layerName);
    final pages = {for (final m in made) m.page};
    for (final p in pages) {
      ink.setPage(p, [
        ...ink.on(p),
        for (final m in made)
          if (m.page == p)
            for (final i in m.items) i.onLayer(layer.id),
      ]);
    }
    _done(s, by);
    return {
      'added': made.length,
      'layer': layer.name,
      if (!layer.visible)
        'note': 'The layer "${layer.name}" is hidden, so they don\'t show.',
      'pages': [for (final p in pages) p + 1],
    };
  }

  /// The [index]th item on [page] of [ink], on a layer it still has.
  static InkItem _item(ScoreInk ink, int page, Object? index) {
    final items = ink.on(page);
    final i = index is num ? index.toInt() : int.tryParse('$index');
    if (i == null ||
        i < 0 ||
        i >= items.length ||
        ink.layerById(items[i].layer) == null) {
      throw ToolError(
        'No marking with index $index on page ${page + 1}. Use '
        'list_markings.',
      );
    }
    return items[i];
  }

  static Future<Map<String, Object?>> _update(
    Map<String, Object?> args,
    AiAssistant by,
  ) async {
    final s = args.score('score_id');
    final page = _page(args, s);
    final aspects = await _aspects(s);
    AnnotationSession.finishTyping({s.id});
    final ink = ScoreInk.of(s.id);
    args.checkFingerprint(_fingerprint(ink, page), 'list_markings');
    final changes = args.each('changes', max: maxMarkings, (m) {
      final item = _item(ink, page, m['index']);
      return (
        index: m.integer('index')!,
        item: _changed(item, m),
        layer: _layerName(m),
      );
    });
    if ({for (final c in changes) c.index}.length < changes.length) {
      throw ToolError(
        'The same index is given twice: put everything to change about a '
        'marking in one change',
      );
    }
    BackupTools.guard(args, by);
    final items = [...ink.on(page)];
    for (final c in changes) {
      items[c.index] = switch (c.layer) {
        final name? => c.item.onLayer(_layerNamed(ink, name).id),
        null => c.item,
      };
    }
    ink.setPage(page, items);
    _done(s, by);
    return {'changed': changes.length, ..._onPage(s, page, aspects)};
  }

  static InkItem _changed(InkItem item, Map<String, Object?> m) {
    var out = item;
    switch (m['move_by']) {
      case null:
        break;
      case [final num x, final num y] when x.abs() <= 1 && y.abs() <= 1:
        out = out.moved(Offset(x.toDouble(), y.toDouble()));
      default:
        throw ToolError('move_by must be [across, down], each from -1 to 1');
    }
    if (m.text('text') case final t?) {
      if (item.kind != InkKind.text) throw ToolError('It isn\'t text');
      if (t.isEmpty) throw ToolError('text can\'t be empty');
      out = out.copyWith(text: t);
    }
    if (MarkingJson.colorOf(m, 'color') case final c?) out = out.recoloured(c);
    if (MarkingJson.opacityOf(m) case final o?) out = out.withOpacity(o);
    return out.copyWith(width: MarkingJson.sizeOf(m, item.kind));
  }

  static Future<Map<String, Object?>> _remove(
    Map<String, Object?> args,
    AiAssistant by,
  ) async {
    final s = args.score('score_id');
    final page = _page(args, s);
    final raw = args['indexes'];
    if (raw is! List || raw.isEmpty) {
      throw ToolError('indexes must list at least one marking');
    }
    final aspects = await _aspects(s);
    AnnotationSession.finishTyping({s.id});
    final ink = ScoreInk.of(s.id);
    args.checkFingerprint(_fingerprint(ink, page), 'list_markings');
    final gone = Set<InkItem>.identity()
      ..addAll([for (final r in raw) _item(ink, page, r)]);
    BackupTools.guard(args, by);
    ink.setPage(page, [
      for (final i in ink.on(page))
        if (!gone.contains(i)) i,
    ]);
    _done(s, by);
    return {'removed': gone.length, ..._onPage(s, page, aspects)};
  }
}
