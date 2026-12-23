import 'dart:ui';

import 'ink_model.dart';

/// Points are stored flat ([x0, y0, x1, y1…]) and rounded, to keep the
/// files small.
List<double> _flat(List<Offset> points) => [
  for (final p in points) ...[_r(p.dx), _r(p.dy)],
];

double _r(double v) => (v * 10000).roundToDouble() / 10000;

List<Offset> _points(Object? o) {
  final l = ((o as List?) ?? const []).cast<num>();
  return [
    for (var i = 0; i + 1 < l.length; i += 2)
      Offset(l[i].toDouble(), l[i + 1].toDouble()),
  ];
}

Map<String, Object?> inkToJson(Map<int, List<InkItem>> pages) => {
  for (final e in pages.entries)
    if (e.value.isNotEmpty)
      '${e.key}': [
        for (final i in e.value)
          {
            'k': i.kind.name,
            'l': i.layer,
            'c': i.color.toARGB32(),
            'w': i.width,
            if (i.opacity != 1) 'o': i.opacity,
            'p': _flat(i.points),
            if (i.pressures.isNotEmpty)
              'f': [for (final f in i.pressures) _r(f)],
            if (i.tilts.isNotEmpty) 'a': [for (final a in i.tilts) _r(a)],
            if (i.text.isNotEmpty) 't': i.text,
            // Style ('s') was added later: optional, and older readers
            // skip it.
            if (!i.style.isPlain) 's': i.style.toJson(),
          },
      ],
};

/// [i] as it is once saved and read again: its points are rounded.
InkItem asSaved(InkItem i) {
  final pages = <int, List<InkItem>>{};
  inkFromJson(
    pages,
    inkToJson({
      0: [i],
    }),
  );
  return pages[0]!.single;
}

void inkFromJson(Map<int, List<InkItem>> pages, Map<String, Object?> j) {
  for (final e in j.entries) {
    final page = int.tryParse(e.key);
    if (page == null) continue;
    pages[page] = [
      for (final m
          in ((e.value as List?) ?? const []).cast<Map<Object?, Object?>>())
        InkItem(
          kind: InkKind.values.asNameMap()[m['k']] ?? InkKind.pen,
          layer: m['l'] as int? ?? 0,
          color: Color(m['c'] as int? ?? 0xFF111111),
          width: (m['w'] as num?)?.toDouble() ?? 2,
          opacity: (m['o'] as num?)?.toDouble() ?? 1,
          points: _points(m['p']),
          pressures: [
            for (final f in ((m['f'] as List?) ?? const []).cast<num>())
              f.toDouble(),
          ],
          // Tilt ('a') was added later: optional, and older readers skip it.
          tilts: [
            for (final a in ((m['a'] as List?) ?? const []).cast<num>())
              a.toDouble(),
          ],
          text: m['t'] as String? ?? '',
          style: InkStyle.fromJson(m['s'] as Map<Object?, Object?>?),
        ),
    ];
  }
}
