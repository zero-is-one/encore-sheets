import 'dart:ui';

import '../../../core/midi/midi_message.dart';
import '../score_view/score_layout.dart';
import 'score_marks.dart';

List<double> _rect(Rect r) => [r.left, r.top, r.width, r.height];
Rect _toRect(Object? o) {
  final l = (o! as List).cast<num>();
  return Rect.fromLTWH(
    l[0].toDouble(),
    l[1].toDouble(),
    l[2].toDouble(),
    l[3].toDouble(),
  );
}

List<double> _offset(Offset o) => [o.dx, o.dy];
Offset _toOffset(Object? o) {
  final l = (o! as List).cast<num>();
  return Offset(l[0].toDouble(), l[1].toDouble());
}

Map<String, Object?> marksToJson(ScoreMarks m) => {
  'bookmarks': [
    for (final b in m.bookmarks)
      {
        'title': b.title,
        'start': b.start,
        'end': b.end,
        'color': b.color.toARGB32(),
        'ownItem': b.ownItem,
        if (b.item.isNotEmpty) 'item': b.item,
      },
  ],
  'links': [
    for (final l in m.links)
      {
        'label': l.label,
        'from': l.from,
        'at': _offset(l.at),
        'to': l.to,
        'landing': _offset(l.landing),
        'color': l.color.toARGB32(),
        'size': ?l.size,
      },
  ],
  'buttons': [
    for (final b in m.buttons)
      {
        'page': b.page,
        'at': _offset(b.at),
        'label': b.label,
        'action': b.action.name,
        'color': b.color.toARGB32(),
        'value': b.value,
        'size': b.size.name,
        if (b.wait > 0) 'wait': b.wait,
        if (b.waitUnit != WaitUnit.seconds) 'waitUnit': b.waitUnit.name,
        if (b.dottedBeat) 'dottedBeat': true,
        if (b.midi.isNotEmpty) 'midi': [for (final x in b.midi) x.toJson()],
      },
  ],
  'pastes': [
    for (final p in m.pastes)
      {
        'from': p.from,
        'rect': _rect(p.rect),
        'page': p.page,
        'at': _offset(p.at),
      },
  ],
  'cuts': [
    for (final c in m.cuts) {'page': c.page, 'rect': _rect(c.rect)},
  ],
  'zones': {
    for (final e in m.zones.entries)
      '${e.key}': [for (final r in e.value) _rect(r)],
  },
  'crops': {for (final e in m.crops.entries) '${e.key}': _rect(e.value)},
  'angles': {for (final e in m.angles.entries) '${e.key}': e.value},
  'splits': {for (final e in m.splits.entries) '${e.key}': e.value},
  if (m.noStops.isNotEmpty) 'noStops': [...m.noStops]..sort(),
  'zooms': {for (final e in m.zooms.entries) '${e.key}': e.value.toJson()},
  'landscapeZooms': {
    for (final e in m.landscapeZooms.entries) '${e.key}': e.value.toJson(),
  },
  if (m.notes.isNotEmpty) 'notes': [for (final n in m.notes) n.toJson()],
};

/// Leaves out of [marks] ([marksToJson]) what's on or goes to a page from
/// [pages] (0-based) on, for a copy that has no such page: a piece keeps
/// marks for the pages it no longer shows.
void clipMarks(Map<String, Object?> marks, int pages) {
  bool past(Object? page) => page is int && page >= pages;
  void drop(String key, bool Function(Map<Object?, Object?> m) gone) =>
      (marks[key] as List?)?.removeWhere((m) => gone(m as Map));
  drop('bookmarks', (b) => past(b['start']));
  for (final b in (marks['bookmarks'] as List?) ?? const []) {
    if (past((b as Map)['end'])) b['end'] = pages - 1;
  }
  drop('links', (l) => past(l['from']) || past(l['to']));
  drop('buttons', (b) => past(b['page']));
  drop('pastes', (p) => past(p['from']) || past(p['page']));
  drop('cuts', (c) => past(c['page']));
  drop('notes', (n) => past(n['page']));
  for (final key in const [
    'zones', 'crops', 'angles', 'splits', 'zooms', 'landscapeZooms', //
  ]) {
    (marks[key] as Map?)?.removeWhere((p, _) => past(int.parse('$p')));
  }
  (marks['noStops'] as List?)?.removeWhere(past);
}

extension CopyMarks on ScoreMarks {
  /// Replaces every mark with a copy of [other]'s (not saved: call
  /// [ScoreMarks.changed] or a page remap after).
  void copyFrom(ScoreMarks other) {
    final m = marksFromJson(id, marksToJson(other));
    pageChanges++;
    bookmarks
      ..clear()
      ..addAll(m.bookmarks);
    links
      ..clear()
      ..addAll(m.links);
    buttons
      ..clear()
      ..addAll(m.buttons);
    pastes
      ..clear()
      ..addAll(m.pastes);
    cuts
      ..clear()
      ..addAll(m.cuts);
    zones
      ..clear()
      ..addAll(m.zones);
    crops
      ..clear()
      ..addAll(m.crops);
    angles
      ..clear()
      ..addAll(m.angles);
    splits
      ..clear()
      ..addAll(m.splits);
    noStops
      ..clear()
      ..addAll(m.noStops);
    zooms
      ..clear()
      ..addAll(m.zooms);
    landscapeZooms
      ..clear()
      ..addAll(m.landscapeZooms);
    notes
      ..clear()
      ..addAll(m.notes);
    forgetZoneSearch();
  }
}

ScoreMarks marksFromJson(int id, Map<String, Object?> j) {
  List<Map<String, Object?>> list(String key) => [
    for (final e in (j[key] as List?) ?? const []) (e as Map).cast(),
  ];
  Map<String, Object?> map(String key) => ((j[key] as Map?) ?? const {}).cast();
  final m = ScoreMarks.empty(id);
  m.bookmarks.addAll([
    for (final b in list('bookmarks'))
      Bookmark(
        title: b['title'] as String? ?? '',
        start: b['start'] as int? ?? 0,
        end: b['end'] as int?,
        color: Color(b['color'] as int? ?? 0xFFF59E0B),
        ownItem: b['ownItem'] as bool? ?? false,
        item: b['item'] as String? ?? '',
      ),
  ]);
  m.links.addAll([
    for (final l in list('links'))
      JumpLink(
        label: l['label'] as String? ?? '',
        from: l['from'] as int? ?? 0,
        at: _toOffset(l['at']),
        to: l['to'] as int? ?? 0,
        landing: _toOffset(l['landing']),
        color: switch (l['color']) {
          final int c => Color(c),
          _ => linkColors.first,
        },
        size: (l['size'] as num?)?.toDouble(),
      ),
  ]);
  WaitUnit unit(Object? name) =>
      WaitUnit.values.asNameMap()[name] ?? WaitUnit.seconds;
  m.buttons.addAll([
    for (final b in list('buttons'))
      PageButton(
        page: b['page'] as int? ?? 0,
        at: _toOffset(b['at']),
        label: b['label'] as String? ?? '',
        action:
            ButtonAction.values.asNameMap()[b['action']] ?? ButtonAction.page,
        color: Color(b['color'] as int? ?? 0xFF38BDF8),
        value: b['value'] as String? ?? '',
        size: ButtonSize.values.asNameMap()[b['size']] ?? ButtonSize.medium,
        wait: ((b['wait'] as num?)?.toInt() ?? 0).clamp(
          0,
          unit(b['waitUnit']).most,
        ),
        waitUnit: unit(b['waitUnit']),
        dottedBeat: b['dottedBeat'] == true,
        midi: [
          for (final x in (b['midi'] as List?) ?? const [])
            if (x is Map) MidiMessage.fromJson(x.cast()),
        ],
      ),
  ]);
  m.pastes.addAll([
    for (final p in list('pastes'))
      PastedMusic(
        from: p['from'] as int? ?? 0,
        rect: _toRect(p['rect']),
        page: p['page'] as int? ?? 0,
        at: _toOffset(p['at']),
      ),
  ]);
  m.cuts.addAll([
    for (final c in list('cuts'))
      (page: c['page'] as int? ?? 0, rect: _toRect(c['rect'])),
  ]);
  m.notes.addAll(list('notes').map(PracticeNote.fromJson));
  for (final e in map('zones').entries) {
    m.zones[int.parse(e.key)] = [for (final r in e.value! as List) _toRect(r)];
  }
  for (final e in map('crops').entries) {
    m.crops[int.parse(e.key)] = _toRect(e.value);
  }
  for (final e in map('angles').entries) {
    m.angles[int.parse(e.key)] = (e.value! as num).toDouble();
  }
  for (final e in map('splits').entries) {
    m.splits[int.parse(e.key)] = (e.value! as num).toDouble();
  }
  for (final p in (j['noStops'] as List?) ?? const []) {
    if (p is num) m.noStops.add(p.toInt());
  }
  for (final e in map('zooms').entries) {
    if (PageZoom.fromJson(e.value) case final z?) m.zooms[int.parse(e.key)] = z;
  }
  for (final e in map('landscapeZooms').entries) {
    if (PageZoom.fromJson(e.value) case final z?) {
      m.landscapeZooms[int.parse(e.key)] = z;
    }
  }
  return m;
}
