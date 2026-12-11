import 'dart:typed_data';

import 'msb_curves.dart';
import 'msb_db.dart';

/// A point in page units: PDF points (or image pixels), from the page's
/// top-left, y down.
typedef MsPoint = ({double x, double y});

/// A mark drawn in MobileSheets, decoded from its database rows into page
/// units, before it becomes Encore ink.
sealed class MsMark {
  const MsMark({required this.page, required this.layer, required this.alpha});

  /// Song page (0-based) and the layer's position on it.
  final int page;
  final int layer;

  /// 0–1.
  final double alpha;
}

/// Freehand pen or highlighter strokes, already flattened to polylines.
class MsStroke extends MsMark {
  const MsStroke({
    required super.page,
    required super.layer,
    required super.alpha,
    required this.paths,
    required this.color,
    this.highlighter = false,
    this.dashed = false,
  });

  /// One polyline per path, each with its width.
  final List<({double width, List<MsPoint> points})> paths;
  final int color;
  final bool highlighter;
  final bool dashed;
}

enum MsShapeKind { line, rectangle, ellipse, arrow, crescendo, decrescendo }

/// A shape: straight lines, a box, an ellipse, an arrow or a hairpin.
class MsShape extends MsMark {
  const MsShape({
    required super.page,
    required super.layer,
    required super.alpha,
    required this.kind,
    required this.points,
    required this.color,
    required this.width,
    this.fill,
    this.dashed = false,
    this.highlighter = false,
    this.opening = 8,
  });

  final MsShapeKind kind;

  /// Line: segment ends in pairs. Rectangle and ellipse: top-left and
  /// bottom-right. Arrow: tail, tip. Hairpin: the closed end, then the
  /// open end's x (y unused).
  final List<MsPoint> points;
  final int color;
  final double width;

  /// Fill color (null: none).
  final int? fill;
  final bool dashed;

  /// A highlighter line or filled highlighter box.
  final bool highlighter;

  /// A hairpin's half-opening.
  final double opening;
}

/// A piano staff built from pieces: a start, then middles and ends.
class MsPianoStaff extends MsMark {
  const MsPianoStaff({
    required super.page,
    required super.layer,
    required this.x,
    required this.centerY,
    required this.scale,
    required this.pieces,
  }) : super(alpha: 1);

  final double x;
  final double centerY;
  final double scale;

  /// 1 middle, 2 single barline end, 3 double barline end.
  final List<int> pieces;
}

class MsText extends MsMark {
  const MsText({
    required super.page,
    required super.layer,
    required super.alpha,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
    required this.text,
    required this.color,
    required this.size,
    this.font = 0,
    this.bold = false,
    this.italic = false,
    this.fill,
    this.border,
    this.borderWidth = 1,
    this.align = 0,
    this.lineSpacing = 1,
    this.autoSize = true,
  });

  final double left;
  final double top;
  final double right;
  final double bottom;
  final String text;
  final int color;

  /// Text height in page units.
  final double size;

  /// MobileSheets' font number (0–11).
  final int font;
  final bool bold;
  final bool italic;
  final int? fill;
  final int? border;
  final double borderWidth;

  /// 0 left, 1 center, 2 right.
  final int align;
  final double lineSpacing;
  final bool autoSize;
}

/// A stamp: a glyph from one of MobileSheets' symbol fonts, a bundled
/// picture (`raw:` names) or the user's own image.
class MsStamp extends MsMark {
  const MsStamp({
    required super.page,
    required super.layer,
    required super.alpha,
    required this.x,
    required this.y,
    required this.size,
    this.color,
    this.font = 0,
    this.symbol = '',
    this.file = '',
  });

  /// The stamp box's top-left.
  final double x;
  final double y;

  /// Glyph: font size in page units. Image: 12 is its own size.
  final double size;
  final int? color;

  /// Glyph stamps: font 1–5 and its character.
  final int font;
  final String symbol;

  /// Image stamps: `raw:<name>` or a path under the stamps folder.
  final String file;

  bool get glyph => file.isEmpty;
}

/// A layer as MobileSheets lists it on a page.
typedef MsLayer = ({String name, bool visible});

/// Song [songId]'s marks in stacking order, and each page's layers.
/// Marks that can't be read are left out and counted in [skipped].
({List<MsMark> marks, Map<int, List<MsLayer>> layers, int skipped}) readMarks(
  MsbDatabase db,
  int songId,
) {
  final layers = <int, List<MsLayer>>{};
  for (final r in db.rows(
    'SELECT Page, Name, Visible FROM Layers WHERE SongId = ? ORDER BY Page, LayerIndex, Id',
    [songId],
  )) {
    layers.putIfAbsent(_i(r['Page']), () => []).add((
      name: '${r['Name'] ?? ''}'.trim(),
      visible: _i(r['Visible']) != 0,
    ));
  }
  final marks = <MsMark>[];
  var skipped = 0;
  for (final r in db.rows(
    'SELECT * FROM AnnotationsBase WHERE SongId = ? ORDER BY Page, Layer, Id',
    [songId],
  )) {
    final id = _i(r['Id']);
    final version = _i(r['Version']);
    var zoom = _d(r['Zoom']);
    if (zoom == 0) zoom = 1;
    var zoomY = _d(r['ZoomY']);
    if (zoomY == 0) zoomY = zoom;
    // Version 0: on-screen pixels at the zoom of the day.
    final (sx, sy) = version == 0 ? (1 / zoom, 1 / zoomY) : (1.0, 1.0);
    final p = _points(db, id);
    final base = (
      page: _i(r['Page']) < 0 ? 0 : _i(r['Page']),
      layer: _i(r['Layer']),
      alpha: (_i(r['Opacity']).clamp(0, 100) * 2.55).floor() / 255,
    );
    MsPoint at(int i) => (x: p[i] * sx, y: p[i + 1] * sy);
    final MsMark? mark = switch (_i(r['Type'])) {
      1 || 2 || 6 => _drawn(
        db,
        id,
        _i(r['Type']),
        p,
        base,
        at,
        zoomY,
        sx,
        // Old marks with no page size are always curves through midpoints.
        legacyCurves: version == 0 && _d(r['SourcePageWidth']) == 0,
      ),
      0 => _text(db, id, p, base, at, sx),
      3 => _stamp(db, id, p, base, at),
      _ => null,
    };
    if (mark == null) {
      skipped++;
    } else {
      marks.add(mark);
    }
  }
  return (marks: marks, layers: layers, skipped: skipped);
}

typedef _Base = ({int page, int layer, double alpha});

List<double> _points(MsbDatabase db, int id) {
  final rows = db.rows(
    'SELECT Points FROM AnnotationPoints WHERE AnnotationId = ? ORDER BY Id LIMIT 1',
    [id],
  );
  final blob = rows.isEmpty ? null : rows.first['Points'];
  if (blob is! List<int>) return const [];
  final bytes = Uint8List.fromList(blob);
  final data = ByteData.sublistView(bytes);
  return [
    for (var i = 0; i + 8 <= bytes.length; i += 8)
      data.getFloat64(i, Endian.little),
  ];
}

MsMark? _drawn(
  MsbDatabase db,
  int id,
  int type,
  List<double> p,
  _Base b,
  MsPoint Function(int) at,
  double zoomY,
  double scale, {
  bool legacyCurves = false,
}) {
  final rows = db.rows(
    'SELECT * FROM DrawAnnotations WHERE BaseId = ? ORDER BY Id DESC LIMIT 1',
    [id],
  );
  if (rows.isEmpty) return null;
  final d = rows.first;
  final color = _i(d['LineColor']);
  final fill = _i(d['FillColor']);
  final width = _d(d['LineWidth']) * scale;
  final mode = _i(d['DrawMode']);
  final pen = _i(d['PenMode']);
  final dashed = pen == 3 || pen == 4;
  final highlighter = type == 2;
  if ((type == 1 && mode == 0) || (type == 2 && mode == 2)) {
    final paths = freehandPaths(p, scale, midpoints: legacyCurves);
    if (paths.isEmpty) return null;
    return MsStroke(
      page: b.page,
      layer: b.layer,
      alpha: b.alpha,
      paths: paths,
      color: color,
      highlighter: highlighter,
      dashed: dashed,
    );
  }
  MsShape shape(MsShapeKind kind, List<MsPoint> points, {double opening = 8}) =>
      MsShape(
        page: b.page,
        layer: b.layer,
        alpha: b.alpha,
        kind: kind,
        points: points,
        color: color,
        width: width,
        fill: fill == 0 ? null : fill,
        dashed: dashed,
        highlighter: highlighter,
        opening: opening,
      );
  if (type != 6 && mode > 1) return null;
  switch (mode) {
    case 0 when p.length >= 4:
      return shape(MsShapeKind.line, [
        for (var i = 0; i + 3 < p.length; i += 4) ...[at(i), at(i + 2)],
      ]);
    case 1 when p.length >= 4:
      return shape(MsShapeKind.rectangle, [at(0), at(2)]);
    case 2 when p.length >= 4:
      if ((p[3] - p[1]).abs() > 1e-4) {
        return shape(MsShapeKind.ellipse, [at(0), at(2)]);
      }
      // A circle: centre and radius.
      final c = at(0);
      final r = (p[2] - p[0]).abs() * scale;
      return shape(MsShapeKind.ellipse, [
        (x: c.x - r, y: c.y - r),
        (x: c.x + r, y: c.y + r),
      ]);
    case 3 when p.length >= 4:
      return shape(MsShapeKind.arrow, [at(0), at(2)]);
    case 4 || 5 when p.length >= 5:
      // A height above 100 is an old value: the default 8 at that zoom.
      final h = p[4] > 100 ? 8 / zoomY : p[4] * scale;
      return shape(
        mode == 4 ? MsShapeKind.crescendo : MsShapeKind.decrescendo,
        [at(0), at(2)],
        opening: h,
      );
    case 6 when p.length >= 4:
      final n = p[3].round().clamp(0, p.length - 4);
      return MsPianoStaff(
        page: b.page,
        layer: b.layer,
        x: p[0] * scale,
        centerY: p[1] * scale,
        scale: p[2] * scale,
        pieces: [for (final v in p.sublist(4, 4 + n)) v.round()],
      );
  }
  return null;
}

MsMark? _text(
  MsbDatabase db,
  int id,
  List<double> p,
  _Base b,
  MsPoint Function(int) at,
  double scale,
) {
  final rows = db.rows(
    'SELECT * FROM TextboxAnnotations WHERE BaseId = ? ORDER BY Id DESC LIMIT 1',
    [id],
  );
  if (rows.isEmpty || p.length < 4) return null;
  final t = rows.first;
  final text = '${t['Text'] ?? ''}'
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n');
  if (text.trim().isEmpty) return null;
  final style = _i(t['FontStyle']);
  final fill = _i(t['FillColor']);
  final tl = at(0);
  final br = at(2);
  return MsText(
    page: b.page,
    layer: b.layer,
    alpha: b.alpha,
    left: tl.x,
    top: tl.y,
    right: br.x,
    bottom: br.y,
    text: text,
    color: _i(t['TextColor']),
    size: _d(t['FontSize']) * scale,
    font: _i(t['FontFamily']),
    bold: style & 1 != 0,
    italic: style & 2 != 0,
    fill: fill == 0 ? null : fill,
    border: _i(t['HasBorder']) != 0 ? _i(t['BorderColor']) : null,
    borderWidth: _d(t['BorderWidth']) * scale,
    align: _i(t['TextAlign']).clamp(0, 2),
    lineSpacing: _d(t['LineSpacing']) <= 0
        ? 1
        : _d(t['LineSpacing']).clamp(0.5, 3),
    autoSize: _i(t['AutoSize']) != 0,
  );
}

MsMark? _stamp(
  MsbDatabase db,
  int id,
  List<double> p,
  _Base b,
  MsPoint Function(int) at,
) {
  final rows = db.rows(
    'SELECT * FROM StampAnnotations WHERE BaseId = ? ORDER BY Id DESC LIMIT 1',
    [id],
  );
  if (rows.isEmpty || p.length < 2) return null;
  final s = rows.first;
  final kind = _i(s['Type']);
  final color = _i(s['Color']);
  final pos = at(0);
  return MsStamp(
    page: b.page,
    layer: b.layer,
    alpha: b.alpha,
    x: pos.x,
    y: pos.y,
    size: _d(s['Size']) <= 0 ? 12 : _d(s['Size']),
    color: color == 0 ? null : color,
    font: kind == 2 ? _i(s['Font']) : 0,
    symbol: kind == 2 ? '${s['Symbol'] ?? ''}' : '',
    file: kind == 2 ? '' : '${s['FilePath'] ?? ''}',
  );
}

int _i(Object? v) => switch (v) {
  final int i => i,
  final double d => d.round(),
  final String s => int.tryParse(s) ?? 0,
  _ => 0,
};

double _d(Object? v) => switch (v) {
  final num n => n.toDouble(),
  final String s => double.tryParse(s) ?? 0,
  _ => 0,
};
