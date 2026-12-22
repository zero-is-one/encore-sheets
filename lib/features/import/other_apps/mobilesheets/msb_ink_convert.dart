import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../reader/annotation/ink/ink_model.dart';
import '../../../reader/annotation/stamps/stamp_catalog.dart';
import '../../../reader/annotation/stamps/stamp_kinds.dart';
import 'msb_ink.dart';

/// Where a song page's marks land: the whole page, [width] × [height] page
/// units (turned as shown), and the corner of the part MobileSheets showed
/// ([left], [top]), which its mark coordinates start from.
typedef MsPageFrame = ({double width, double height, double left, double top});

/// Why a mark wasn't brought in.
enum MsSkip { stamp, image }

/// A custom stamp picture as Encore keeps it: its `img:` id and its
/// height in page units at size 12.
typedef MsImageStamp = ({String id, double height});

/// Turns MobileSheets marks into Encore ink on a page of [frame], on
/// layer [layer]. A stamp Encore has no match for is left out and noted
/// in [skipped]; [imageStamp] gives a custom picture (null: none).
List<InkItem> convertMark(
  MsMark m,
  MsPageFrame frame, {
  required int layer,
  MsImageStamp? Function(MsStamp s)? imageStamp,
  void Function(MsSkip why)? skipped,
}) {
  final c = _Convert(frame, layer);
  return switch (m) {
    MsStroke() => c.stroke(m),
    MsShape() => c.shape(m),
    MsPianoStaff() => c.pianoStaff(m),
    MsText() => [c.text(m)],
    MsStamp() => c.stamp(m, imageStamp, skipped),
  };
}

/// MobileSheets colors keep their alpha in the mark's opacity.
Color msColor(int argb) => Color(argb | 0xFF000000);

class _Convert {
  _Convert(this.f, this.layer);

  final MsPageFrame f;
  final int layer;

  Offset at(MsPoint p) =>
      Offset((f.left + p.x) / f.width, (f.top + p.y) / f.height);

  /// Page units to points on a page 800 wide.
  double units(double v) => v / f.width * 800;

  InkItem line(
    List<MsPoint> points, {
    required int color,
    required double width,
    required double alpha,
    bool highlighter = false,
    bool dashed = false,
    bool straight = true,
    Color? fill,
  }) => InkItem(
    kind: highlighter ? InkKind.highlighter : InkKind.pen,
    layer: layer,
    color: msColor(color),
    width: math.max(units(width), 0.2),
    opacity: alpha,
    points: [for (final p in points) at(p)],
    style: InkStyle(dashed: dashed, straight: straight, fill: fill),
  );

  List<InkItem> stroke(MsStroke s) => [
    for (final path in s.paths)
      line(
        // A single tap: a dot, drawn as a stroke that barely moves.
        path.points.length == 1
            ? [
                path.points.first,
                (x: path.points.first.x + 0.01, y: path.points.first.y),
              ]
            : path.points,
        color: s.color,
        width: path.width,
        alpha: s.alpha,
        highlighter: s.highlighter,
        dashed: s.dashed,
        straight: false,
      ),
  ];

  List<InkItem> shape(MsShape s) {
    List<InkItem> lines(
      List<List<MsPoint>> paths, {
      double? width,
      int? color,
    }) => [
      for (final p in paths)
        line(
          p,
          color: color ?? s.color,
          width: width ?? s.width,
          alpha: s.alpha,
          highlighter: s.highlighter,
          dashed: s.dashed,
        ),
    ];
    switch (s.kind) {
      case MsShapeKind.line:
        return lines([
          for (var i = 0; i + 1 < s.points.length; i += 2)
            [s.points[i], s.points[i + 1]],
        ]);
      case MsShapeKind.rectangle:
        final [a, b] = s.points;
        if (s.highlighter) {
          // One solid box in the line color.
          return [
            InkItem(
              kind: InkKind.highlighter,
              layer: layer,
              color: msColor(s.color),
              width: math.max(units(s.width), 1),
              opacity: s.alpha,
              points: [at(a), at(b)],
              style: const InkStyle(box: true),
            ),
          ];
        }
        final outline = [a, (x: b.x, y: a.y), b, (x: a.x, y: b.y), a];
        return [
          if (s.fill case final fill?)
            InkItem(
              kind: InkKind.highlighter,
              layer: layer,
              color: msColor(fill),
              width: 1,
              opacity: s.alpha,
              points: [at(a), at(b)],
              style: const InkStyle(box: true),
            ),
          ...lines([outline]),
        ];
      case MsShapeKind.ellipse:
        final [a, b] = s.points;
        final cx = (a.x + b.x) / 2, cy = (a.y + b.y) / 2;
        final rx = (b.x - a.x).abs() / 2, ry = (b.y - a.y).abs() / 2;
        List<MsPoint> ring(double sx, double sy) => [
          for (var i = 0; i <= 48; i++)
            (
              x: cx + sx * math.cos(i / 48 * 2 * math.pi),
              y: cy + sy * math.sin(i / 48 * 2 * math.pi),
            ),
        ];
        return [
          line(
            ring(rx, ry),
            color: s.color,
            width: s.width,
            alpha: s.alpha,
            highlighter: s.highlighter,
            dashed: s.dashed,
            fill: switch (s.fill) {
              final fill? => msColor(fill).withValues(alpha: s.alpha),
              null => null,
            },
          ),
        ];
      case MsShapeKind.arrow:
        final [tail, tip] = s.points;
        final dx = tip.x - tail.x, dy = tip.y - tail.y;
        final len = math.sqrt(dx * dx + dy * dy);
        if (len == 0) return const [];
        final l = len.clamp(3.3 * s.width, 22 * s.width);
        final side = 0.397 * l + 7.35;
        final angle = math.atan2(dy, dx);
        MsPoint wing(double turn) => (
          x: tip.x - side * math.cos(angle + turn),
          y: tip.y - side * math.sin(angle + turn),
        );
        return lines([
          [tail, tip],
          [wing(math.pi / 6), tip, wing(-math.pi / 6)],
        ]);
      case MsShapeKind.crescendo || MsShapeKind.decrescendo:
        final [tip, open] = s.points;
        return lines([
          [
            (x: open.x, y: tip.y - s.opening),
            tip,
            (x: open.x, y: tip.y + s.opening),
          ],
        ]);
    }
  }

  /// Two staves joined at the left, the width and height MobileSheets
  /// gives its piano staff, with the end barline its last piece asks for.
  List<InkItem> pianoStaff(MsPianoStaff s) {
    final w = (100 + 48 * s.pieces.length) * s.scale;
    final h = 154 * s.scale;
    final top = s.centerY - h / 2;
    final gap = h / 20;
    final ys = [
      for (var i = 0; i < 5; i++) top + (2 + i) * gap,
      for (var i = 0; i < 5; i++) top + (14 + i) * gap,
    ];
    final right = s.x + w;
    const black = 0xFF000000;
    final thin = math.max(s.scale * 1.2, 0.3);
    final out = [
      for (final y in ys)
        line(
          [(x: s.x, y: y), (x: right, y: y)],
          color: black,
          width: thin,
          alpha: 1,
        ),
      line(
        [(x: s.x, y: ys.first), (x: s.x, y: ys.last)],
        color: black,
        width: thin * 1.5,
        alpha: 1,
      ),
    ];
    final end = s.pieces.isEmpty ? 0 : s.pieces.last;
    if (end == 2 || end == 3) {
      out.add(
        line(
          [(x: right, y: ys.first), (x: right, y: ys.last)],
          color: black,
          width: thin,
          alpha: 1,
        ),
      );
    }
    if (end == 3) {
      out.add(
        line(
          [
            (x: right - 3 * thin, y: ys.first),
            (x: right - 3 * thin, y: ys.last),
          ],
          color: black,
          width: thin,
          alpha: 1,
        ),
      );
    }
    return out;
  }

  InkItem text(MsText t) {
    final fill = t.fill;
    final border = t.border;
    return InkItem(
      kind: InkKind.text,
      layer: layer,
      color: msColor(t.color),
      width: math.max(units(t.size), 4),
      opacity: t.alpha,
      points: [at((x: t.left, y: t.top))],
      text: t.text,
      style: InkStyle(
        font: _font(t.font),
        bold: t.bold || t.font == 8 || t.font == 9,
        italic: t.italic,
        align: InkAlign.values[t.align.clamp(0, 2)],
        fill: fill == null ? null : msColor(fill),
        border: border != null,
        borderWidth: border == null ? null : units(t.borderWidth),
        borderColor: border == null ? null : msColor(border),
        lineSpacing: t.lineSpacing,
        boxWidth: t.autoSize ? null : units((t.right - t.left).abs()),
        boxHeight: t.autoSize ? null : units((t.bottom - t.top).abs()),
      ),
    );
  }

  List<InkItem> stamp(
    MsStamp s,
    MsImageStamp? Function(MsStamp s)? imageStamp,
    void Function(MsSkip why)? skipped,
  ) {
    String? id;
    var size = units(s.size);
    final color = s.color == null ? Colors.black : msColor(s.color!);
    if (s.glyph) {
      if (_glyphs[(s.font, s.symbol)] case final name?) {
        id = '$smuflPrefix$name';
      }
    } else if (s.file.startsWith('raw:')) {
      if (bundledStampGlyph(s.file) case final name?) {
        id = '$smuflPrefix$name';
        // Bundled pictures were about 40 px tall at size 12.
        size = units(s.size / 12 * 40);
      }
    } else {
      final image = imageStamp?.call(s);
      if (image == null) {
        skipped?.call(MsSkip.image);
        return const [];
      }
      id = image.id;
      size = units(image.height * s.size / 12);
    }
    if (id == null) {
      skipped?.call(MsSkip.stamp);
      return const [];
    }
    // MobileSheets places a stamp by its top-left, Encore by its centre.
    final e = stampExtent(id, size) ?? Size.square(size);
    final aspect = f.width / f.height;
    final corner = at((x: s.x, y: s.y));
    return [
      InkItem(
        kind: InkKind.stamp,
        layer: layer,
        color: color,
        width: math.max(size, 4),
        opacity: s.alpha,
        points: [
          corner + Offset(e.width / 800 / 2, e.height / 800 * aspect / 2),
        ],
        text: id,
      ),
    ];
  }
}

/// MobileSheets' text fonts (0–11) as the nearest of Encore's faces.
String _font(int f) => switch (f) {
  1 => 'Roboto Mono',
  3 => 'Lora',
  5 || 6 => 'Oswald',
  10 => 'Patrick Hand',
  11 => 'Caveat',
  _ => 'Roboto',
};

/// The SMuFL glyphs for built-in glyph stamps, by symbol font and
/// character. Stamps not listed here have no known match.
const _glyphs = <(int, String), String>{
  (1, 'b'): 'accidentalFlat',
  (1, '#'): 'accidentalSharp',
  (1, 'n'): 'accidentalNatural',
  (1, '∫'): 'accidentalDoubleFlat',
  (1, '‹'): 'accidentalDoubleSharp',
};

/// The SMuFL glyph closest to a bundled `raw:` stamp picture, judged by
/// its file name (null: none).
String? bundledStampGlyph(String file) {
  final name = file.toLowerCase().replaceAll(RegExp(r'^raw:|\.\w+$'), '');
  for (final (words, glyph) in _bundled) {
    if (words.every(name.contains)) return glyph;
  }
  return null;
}

const _bundled = <(List<String>, String)>[
  (['double', 'flat'], 'accidentalDoubleFlat'),
  (['double', 'sharp'], 'accidentalDoubleSharp'),
  (['flat'], 'accidentalFlat'),
  (['sharp'], 'accidentalSharp'),
  (['natural'], 'accidentalNatural'),
  (['fermat'], 'fermataAbove'),
  (['segno'], 'segno'),
  (['coda'], 'coda'),
  (['breath'], 'breathMarkComma'),
  (['caesura'], 'caesura'),
  (['staccatis'], 'articStaccatissimoAbove'),
  (['staccato'], 'articStaccatoAbove'),
  (['tenuto'], 'articTenutoAbove'),
  (['marcato'], 'articMarcatoAbove'),
  (['accent'], 'articAccentAbove'),
  (['mordent'], 'ornamentMordent'),
  (['trill'], 'ornamentTrill'),
  (['turn'], 'ornamentTurn'),
  (['up', 'bow'], 'stringsUpBow'),
  (['upbow'], 'stringsUpBow'),
  (['down', 'bow'], 'stringsDownBow'),
  (['downbow'], 'stringsDownBow'),
  (['pedal', 'up'], 'keyboardPedalUp'),
  (['pedal'], 'keyboardPedalPed'),
  (['harmonic'], 'stringsHarmonic'),
  (['8va'], 'ottavaAlta'),
];
