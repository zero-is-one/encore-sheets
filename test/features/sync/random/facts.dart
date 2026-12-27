import 'dart:convert';

import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/values/value_match.dart';
import 'package:encore_sheets/features/reader/annotation/layers/annotation_layer.dart';
import 'package:encore_sheets/features/sync/model/details_view.dart';
import 'package:encore_sheets/features/sync/model/ink_parts.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';

/// Everything a library says, taken apart into the smallest things a user
/// can add, change or remove: a bookmark, a stroke, a song in a setlist. By
/// name: `<kind>/<uid>` for what holds others (a score, setlist, library or
/// paper) and `<kind>/<uid>/<what>` for what's in it.
typedef Facts = Map<String, String>;

/// A stroke that's only on a layer sync made for another device's version.
const onKeptLayer = 'kept';

/// The order of a score's links: no fact a user changes by itself, but the
/// same everywhere.
const linkOrder = 'link order';

/// The music on each page of the PDF with a hash.
typedef MusicOf = List<int>? Function(String hash);

/// The score, setlist, library or paper that fact [name] is in.
String holderOf(String name) => name.split('/').take(2).join('/');

/// The music on each page of score [uid].
List<int> musicOn(Snapshot s, String uid, MusicOf music) {
  final score = s.scores[uid];
  if (score == null) return const [];
  final book = score.isItem ? s.scores[score.parent] : score;
  final all = music(book?.pdf?.hash ?? '') ?? const <int>[];
  if (!score.isItem) return all;
  // On from its end: what it keeps for pages it doesn't show.
  final from = (_data(score, ScoreSection.document)['item']! as Map)['from'];
  return [
    for (var i = 0; i < all.length; i++) all[((from! as int) + i) % all.length],
  ];
}

Map<String, Object?> _data(SideScore s, ScoreSection section) =>
    ((s.sections[section]?.data as Map?) ?? const {}).cast();

/// The stroke with ink [item], numbered by where it starts.
int strokeOf(Object? item) {
  final start = ((item! as Map)['p']! as List).cast<num>();
  return (start[0] * 100).round() + 100 * (start[1] * 100).round();
}

Facts factsOf(Snapshot s, MusicOf music) {
  final out = <String, String>{};
  for (final score in s.scores.values) {
    _score(out, score, musicOn(s, score.uid, music));
  }
  for (final g in s.setlists.values) {
    final at = 'list/${g.uid}';
    out[at] = '';
    for (final k in const ['name', 'notes', 'folder', 'library']) {
      out['$at/$k'] = '${g.data[k] ?? ''}';
    }
    for (final n in g.setlistNotes) {
      out['$at/note/${n['text']}'] = '${n['score'] ?? ''}';
    }
    for (final e in g.entries) {
      out[e['u'] == null ? '$at/slot/${e['n']}' : '$at/entry/${e['u']}'] = '';
    }
  }
  for (final g in s.libraries.values) {
    final at = 'library/${g.uid}';
    out[at] = '';
    out['$at/name'] = '${g.data['name']}';
    for (final c
        in ((g.data['categories'] as List?) ?? const [])
            .cast<Map<Object?, Object?>>()) {
      out['$at/category/${c['uid']}'] = '${c['name']}';
      for (final v in ((c['values'] as List?) ?? const []).cast<String>()) {
        out['$at/value/${c['uid']}/${foldValue(v)}'] = '';
      }
    }
  }
  for (final g in s.papers.values) {
    out['paper/${g.uid}'] = '';
    out['paper/${g.uid}/name'] = g.name;
  }
  return out;
}

void _score(Facts out, SideScore s, List<int> music) {
  final at = 'score/${s.uid}';
  out[at] = '';
  if (!s.isItem) out['$at/pages'] = music.join(',');
  final details = _data(s, ScoreSection.details);
  for (final MapEntry(:key, :value) in details.entries) {
    if (const {'marks', 'practice', 'categories'}.contains(key)) continue;
    if (value != null) out['$at/field/$key'] = jsonEncode(value);
  }
  for (final e in categoryValuesIn(details).entries) {
    for (final v in (e.value! as List).cast<String>()) {
      out['$at/value/${e.key}/${foldValue(v)}'] = '';
    }
  }
  final practice = practiceView(details['practice'], details['key']);
  if (practice['metronome'] case {'bpm': final Object bpm}) {
    out['$at/tempo'] = '$bpm';
  }
  String page(Object? p) =>
      p is int && p < music.length ? '${music[p]}' : 'no page';
  final marks = (details['marks'] as Map?) ?? const {};
  for (final b in (marks['bookmarks'] as List?) ?? const []) {
    final m = b as Map;
    final title = m['item'] == null ? m['title'] : 'piece ${m['item']}';
    out['$at/bookmark/$title'] = page(m['start']);
  }
  for (final n in (marks['notes'] as List?) ?? const []) {
    out['$at/note/${(n as Map)['text']}'] = page(n['page']);
  }
  final links = ((marks['links'] as List?) ?? const [])
      .cast<Map<Object?, Object?>>();
  for (final l in links) {
    out['$at/link/${l['label']}'] = page(l['from']);
  }
  if (links.isNotEmpty) {
    out['$at/$linkOrder'] = links.map((l) => l['label']).join(', ');
  }
  for (final e in ((marks['splits'] as Map?) ?? const {}).entries) {
    out['$at/split/${page(int.parse('${e.key}'))}'] = '${e.value}';
  }
  final ink = s.sections[ScoreSection.annotations]?.data;
  for (final MapEntry(key: p, value: items) in inkPagesOf(ink).entries) {
    for (final i in items) {
      final layer = (i! as Map)['l'];
      final name = '$at/stroke/${strokeOf(i)}';
      if (layer is int && AnnotationLayer.isKept(layer)) {
        out[name] ??= onKeptLayer;
      } else {
        out[name] = page(int.parse(p));
      }
    }
  }
  for (final l in librariesIn(s.sections[ScoreSection.groups]?.data)) {
    out['$at/in/$l'] = '';
  }
  final midi = s.sections[ScoreSection.midi]?.data;
  if (midi != null) out['$at/midi'] = jsonEncode(midi);
  final track = _data(s, ScoreSection.audio);
  if (track.isNotEmpty) out['$at/track'] = '${track['name']}';
}
