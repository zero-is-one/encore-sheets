import 'dart:math';

import '../../../../core/library/page_ids.dart';
import '../../../../core/models/score_section.dart';
import '../../model/item_record.dart';
import '../../model/snapshot.dart';
import 'page_layout.dart';
import 'score_items.dart';

/// Puts a score together again from its items ([itemsOf]), on the pages of
/// [pages]. What's on a page those don't have is left out: see [onPages].
class ScoreComposer {
  ScoreComposer(this.items, this.pages);

  final Items items;
  final PageLayout pages;

  /// The content of [section]; null when it has none. [own]: what the score
  /// has where this goes, of which it keeps what's its own (zooms).
  Object? section(ScoreSection section, {SectionValue? own}) =>
      switch (section) {
        ScoreSection.document => _document(),
        ScoreSection.details => _details(own?.data),
        ScoreSection.groups => {
          'libraries': [..._named(libraryItem).keys]..sort(),
        },
        ScoreSection.midi => items[midiItem],
        ScoreSection.annotations => _ink(),
        ScoreSection.audio => _audio(),
        ScoreSection.display => null,
      };

  Map<String, Object?> _named(String start) => {
    for (final MapEntry(:key, :value) in items.entries)
      if (key.startsWith(start)) key.substring(start.length): value,
  };

  Object? _document() {
    if (items[rangeItem] case final Map<Object?, Object?> range) {
      final count = (range['pages'] as List?)?.length ?? 1;
      return {
        'pages': count,
        'item': {
          'parent': range['of'],
          'from': pages.from,
          'to': pages.from + count - 1,
        },
      };
    }
    final d = (items[docItem] as Map?) ?? const {};
    final ids = pages.ids;
    final plain = PageIds.of('${d['h'] ?? ''}', ids.length);
    return {
      'pages': ids.length,
      'asset': ?d['~asset'],
      if (d['~asset'] == null) lacksFile(d) ? missingFile : 'pdf': ?d[fileOf],
      if (d['h'] != '' && !ids.indexed.every((e) => plain[e.$1] == e.$2))
        'ids': ids,
    };
  }

  /// What a score has that says nothing else.
  static const _plain = {
    'title': '',
    'composer': '',
    'era': '',
    'key': '',
    'rating': 0,
    'difficulty': 0,
    'seconds': null,
  };

  Object? _details(Object? own) {
    final had = own is Map ? own : const <Object?, Object?>{};
    final values = <String, List<String>>{};
    for (final MapEntry(:key, :value) in _named(valueItem).entries) {
      (values[key.substring(0, key.indexOf('/'))] ??= []).add('$value');
    }
    return {
      ..._plain,
      // Whatever else a later version keeps, and is empty now.
      for (final k in had.keys)
        if (!const {'marks', 'practice', 'categories', 'tags'}.contains(k) &&
            !_plain.containsKey(k))
          '$k': null,
      ..._named(fieldItem),
      'tags': [..._named(tagItem).values],
      if (values.isNotEmpty) 'categories': values,
      'marks': _marks((had['marks'] as Map?) ?? const {}),
      'practice': {
        for (final k in const ['metronome', 'tuner']) k: ?items[k],
      },
    };
  }

  Map<String, Object?> _marks(Map<Object?, Object?> had) => {
    for (final k in ownMarks) k: ?had[k],
    for (final MapEntry(key: kind, value: keys) in listMarks.entries)
      kind: [
        for (final m
            in (kind == 'links' ? _links : _named('m/$kind/').values)
                .cast<Map<Object?, Object?>>())
          ?_onPage(m.cast(), keys),
      ],
    'bookmarks': [
      for (final b in _named(bookmarkItem).values.cast<Map<Object?, Object?>>())
        if (pages.find((b['pages']! as List).cast()) case final at?)
          {
            for (final e in b.entries)
              if (e.key != 'pages' && e.key != 'range') '${e.key}': e.value,
            'start': at.start,
            'end': b['range'] == true ? at.end : null,
            'ownItem': b['ownItem'] == true,
          },
    ],
    for (final kind in pageMarks)
      kind: {
        for (final MapEntry(:key, :value) in _named('m/$kind/').entries)
          if (pages.indexOf(key) case final i?) '$i': value,
      },
    'noStops': [for (final id in _named('m/noStops/').keys) ?pages.indexOf(id)]
      ..sort(),
    ..._named('m/x/'),
  }..removeWhere((k, v) => k == 'noStops' && (v! as List).isEmpty);

  /// The links, in their order.
  Iterable<Object?> get _links => arranged(
    ((items[linksOrder] as List?) ?? const []).cast(),
    const [],
    {...items.keys.where((n) => n.startsWith(linkItem))},
  ).map((n) => items[n]);

  /// Mark [m] with its page [keys] as numbers; null when one isn't here.
  Map<String, Object?>? _onPage(Map<String, Object?> m, List<String> keys) {
    final out = {...m}..removeWhere((k, _) => k.startsWith('~') || k == 'to');
    for (final k in keys) {
      if (m[k] case final String id) {
        final i = pages.indexOf(id);
        if (i == null) return null;
        out[k] = i;
      }
    }
    if (!keys.contains('to') && m['to'] is String) {
      final i = pages.indexOf(m['to']! as String);
      out['value'] = i == null ? m['~value'] : '${i + 1}';
    }
    return out;
  }

  Object? _ink() {
    final data = {
      for (final MapEntry(:key, :value) in items.entries)
        if (key == inkLayersItem)
          'layers': value
        else if (key.startsWith('${inkItem}x/'))
          key.substring(inkItem.length + 2): value
        else if (key.startsWith(inkItem))
          if (pages.indexOf(key.substring(inkItem.length)) case final i?)
            '$i': value,
    };
    return data.isEmpty ? null : data;
  }

  Object? _audio() {
    final track = items[trackItem];
    if (track is! Map) return null;
    final cues = items[cuesItem];
    return {
      for (final e in track.entries)
        if (e.key != 'h' && !'${e.key}'.startsWith('~')) '${e.key}': e.value,
      lacksFile(track) ? missingFile : 'file': ?track[fileOf],
      'cues': [
        if (cues is Map && cues['of'] == track['h'])
          for (final c in (cues['cues']! as List).cast<Map<Object?, Object?>>())
            if (pages.indexOf('${c['page']}') case final i?)
              {...c.cast<String, Object?>(), 'page': i + 1},
      ],
    };
  }
}

/// [items] without what's on pages [pages] hasn't got, and with bookmarks
/// saying which of theirs are left. What went with its page is forgotten,
/// not removed: no record is kept of it.
Items onPages(Items items, PageLayout pages) {
  bool here(String name, Object? value) {
    if (name.startsWith(inkItem)) {
      return name == inkLayersItem ||
          name.startsWith('${inkItem}x/') ||
          pages.has(name.substring(inkItem.length));
    }
    if (!name.startsWith('m/') || name.startsWith('m/x/')) return true;
    final kind = name.substring(2, name.indexOf('/', 2));
    if (listMarks[kind] case final keys?) {
      return keys.every(
        (k) => switch ((value! as Map)[k]) {
          final String id => pages.has(id),
          _ => true,
        },
      );
    }
    return kind == 'bookmarks' || pages.has(name.substring(kind.length + 3));
  }

  return {
    for (final MapEntry(key: name, :value) in items.entries)
      if (name.startsWith(bookmarkItem))
        name: ?rangeOn(value! as Map, pages)
      else if (here(name, value))
        name: value,
  };
}

/// Bookmark or range of a piece [b] over those of its pages that are in
/// [pages], as a page edit leaves it; null when none is.
Object? rangeOn(Map<Object?, Object?> b, PageLayout pages) {
  final of = (b['pages']! as List).cast<String>();
  final at = pages.find(of);
  if (at == null) return null;
  final now = pages.range(at.start, max(at.start, at.end));
  return now.length == of.length && now.indexed.every((e) => of[e.$1] == e.$2)
      ? b
      : {...b, 'pages': now};
}
