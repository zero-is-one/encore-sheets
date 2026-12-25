import '../../../../core/models/score_section.dart';
import '../../../../core/values/value_match.dart' show foldValue;
import '../../model/details_view.dart';
import '../../model/ink_parts.dart';
import '../../model/item_record.dart';
import '../../model/snapshot.dart';
import 'page_layout.dart';

/// Which part of a score item [name] is in.
ScoreSection sectionOf(String name) => switch (name.split('/').first) {
  existsItem => ScoreSection.display,
  'doc' || 'range' => ScoreSection.document,
  'l' => ScoreSection.groups,
  'midi' => ScoreSection.midi,
  'ink' => ScoreSection.annotations,
  'track' || 'cues' => ScoreSection.audio,
  _ => ScoreSection.details,
};

/// Names of items.
const docItem = 'doc', rangeItem = 'range', trackItem = 'track';
const cuesItem = 'cues', midiItem = 'midi';
const inkItem = 'ink/', inkLayersItem = 'ink/$inkLayersKey';
const libraryItem = 'l/', valueItem = 'v/', tagItem = 't/', fieldItem = 'f/';
const bookmarkItem = 'm/bookmarks/', pieceMark = 'i:', linkItem = 'm/links/';

/// The order of a score's links: the next and previous link, and their
/// numbers, go by it. Named as a setlist's, so earlier versions of the app
/// take it for an arrangement, of nothing they know here.
const linksOrder = 'order';

/// Put back with a value, but no part of what's compared: the file it has,
/// and whether that's missing there.
const fileOf = '~file', isMissing = '~missing';

/// Whether the file of document or track [value] is missing where that's
/// from.
bool lacksFile(Object? value) => value is Map && value[isMissing] == true;

/// Marks kept by page: a map of page to value, or (noStops) a list of
/// pages.
const pageMarks = ['zones', 'crops', 'angles', 'splits'];

/// Marks kept as a list, and which of their keys say a page.
const listMarks = {
  'links': ['from', 'to'],
  'buttons': ['page'],
  'pastes': ['from', 'page'],
  'cuts': ['page'],
  'notes': ['page'],
};

/// Marks each device keeps its own of.
const ownMarks = ['zooms', 'landscapeZooms'];

/// Score [s] taken apart, its pages named as in [pages].
Items itemsOf(SideScore s, PageLayout pages) => {
  for (final MapEntry(key: section, value: v) in s.sections.entries)
    ...switch (section) {
      ScoreSection.document => _document(s, v, pages),
      ScoreSection.details => _details(v, pages),
      ScoreSection.groups => {
        for (final uid in librariesIn(v.data)) '$libraryItem$uid': true,
      },
      ScoreSection.midi => {midiItem: ?v.data},
      ScoreSection.annotations => _ink(v, pages),
      ScoreSection.audio => _audio(v, pages),
      ScoreSection.display => const {},
    },
};

Items _document(SideScore s, SectionValue v, PageLayout pages) {
  final d = (v.data as Map?) ?? const {};
  if (d['item'] case final Map<Object?, Object?> item) {
    final (from, to) = (item['from'] as int? ?? 0, item['to'] as int? ?? 0);
    return {
      rangeItem: {'of': s.parent, 'pages': pages.range(0, to - from)},
    };
  }
  return {
    docItem: {
      'h': documentHash(d),
      'pages': pages.ids,
      '~asset': ?d['asset'],
      fileOf: ?(d['pdf'] ?? d[missingFile]),
      if (d['asset'] == null && d['pdf'] == null) isMissing: true,
    },
  };
}

bool _blank(Object? v) => switch (v) {
  null || '' || 0 || false => true,
  final List<Object?> l => l.isEmpty,
  final Map<Object?, Object?> m => m.isEmpty,
  _ => false,
};

Items _details(SectionValue v, PageLayout pages) {
  final d = ((v.data as Map?) ?? const {}).cast<String, Object?>();
  return {
    for (final MapEntry(:key, :value) in d.entries)
      if (!const {'marks', 'practice', 'categories', 'tags'}.contains(key) &&
          !_blank(value))
        '$fieldItem$key': value,
    for (final t in ((d['tags'] as List?) ?? const []).cast<String>())
      if (t.trim().isNotEmpty) '$tagItem${foldValue(t)}': t,
    for (final e in categoryValuesIn(d).entries)
      for (final x in (e.value! as List).cast<String>())
        '$valueItem${e.key}/${foldValue(x)}': x,
    ..._marks((d['marks'] as Map?) ?? const {}, pages),
    ...practiceView(d['practice'], d['key']),
  };
}

Items _marks(Map<Object?, Object?> marks, PageLayout pages) {
  final out = <String, Object?>{};
  String at(Object? page) => pages.idAt(int.parse('$page'));
  void add(String name, Object? value) {
    var n = 1;
    var key = name;
    while (out.containsKey(key)) {
      key = '$name#${++n}';
    }
    out[key] = value;
  }

  for (final MapEntry(:key, :value) in marks.entries) {
    final kind = '$key';
    if (_blank(value) || ownMarks.contains(kind)) continue;
    if (kind == 'bookmarks' && value is List) {
      for (final b in value.cast<Map<Object?, Object?>>()) {
        final start = b['start'] as int? ?? 0;
        final end = b['end'] as int?;
        final item = '${b['item'] ?? ''}';
        add(
          item.isEmpty
              ? '${bookmarkItem}t:${b['title']}'
              : '$bookmarkItem$pieceMark$item',
          {
            for (final e in b.entries)
              if (!const {'start', 'end', 'ownItem', 'item'}.contains(e.key))
                '${e.key}': e.value,
            if (b['ownItem'] == true) 'ownItem': true,
            if (item.isNotEmpty) 'item': item,
            'pages': pages.range(
              start,
              end == null || end < start ? start : end,
            ),
            if (end != null) 'range': true,
          },
        );
      }
    } else if (listMarks[kind] case final keys? when value is List) {
      for (final m in value.cast<Map<Object?, Object?>>()) {
        final named = {
          for (final e in m.entries)
            '${e.key}': keys.contains(e.key) && e.value is int
                ? at(e.value)
                : e.value,
        };
        // A button's page goes along with that page too.
        if (kind == 'buttons' && m['action'] == 'page') {
          final n = int.tryParse('${m['value']}'.trim());
          if (n != null && n > 0) {
            named
              ..remove('value')
              ..['to'] = at(n - 1)
              ..['~value'] = m['value'];
          }
        }
        add('m/$kind/${fingerprintOf(named)}', named);
      }
    } else if (pageMarks.contains(kind) && value is Map) {
      for (final e in value.entries) {
        out['m/$kind/${at(e.key)}'] = e.value;
      }
    } else if (kind == 'noStops' && value is List) {
      for (final p in value) {
        out['m/$kind/${at(p)}'] = true;
      }
    } else {
      out['m/x/$kind'] = value;
    }
  }
  final links = [...out.keys.where((n) => n.startsWith(linkItem))];
  if (links.isNotEmpty) out[linksOrder] = links;
  return out;
}

Items _ink(SectionValue v, PageLayout pages) => {
  for (final e in inkPagesOf(v.data).entries)
    '$inkItem${pages.idAt(int.parse(e.key))}': e.value,
  inkLayersItem: ?switch (inkLayersOf(v.data)) {
    [] => null,
    final layers => layers,
  },
  if (v.data case final Map<Object?, Object?> d)
    for (final MapEntry(:key, :value) in d.entries)
      if (key != inkLayersKey && int.tryParse('$key') == null)
        '${inkItem}x/$key': value,
};

Items _audio(SectionValue v, PageLayout pages) {
  final d = v.data;
  if (d is! Map) return const {};
  final file = FileRef.inData(d, 'file') ?? FileRef.inData(d, missingFile);
  final of = file?.hash ?? '';
  final cues = (d['cues'] as List?) ?? const [];
  return {
    trackItem: {
      for (final e in d.entries)
        if (!const {'cues', 'file', missingFile}.contains(e.key))
          '${e.key}': e.value,
      'h': of,
      fileOf: ?file?.toJson(),
      if (d['file'] == null) isMissing: true,
    },
    if (cues.isNotEmpty)
      cuesItem: {
        'of': of,
        'cues': [
          for (final c in cues.cast<Map<Object?, Object?>>())
            {
              ...c.cast<String, Object?>(),
              // Counted from 1.
              'page': pages.idAt((c['page']! as int) - 1),
            },
        ],
      },
  };
}
