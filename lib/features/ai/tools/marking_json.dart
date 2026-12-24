import 'dart:ui';

import '../../../core/theme/ink_colors.dart';
import '../../reader/annotation/ink/ink_model.dart';
import '../../reader/annotation/layers/score_layers.dart';
import '../../reader/annotation/rail/shape_look.dart';
import '../../reader/annotation/rail/text_look.dart';
import '../../reader/annotation/shape_kind.dart';
import '../../reader/annotation/stamps/stamp_draw.dart' show textStampSize;
import '../../reader/annotation/stamps/stamps.dart';
import 'tool_kit.dart';

/// What the tools say about one marking, and making one from what an
/// assistant asks for. Places are in page fractions ([0.5, 0.25]: half way
/// across, a quarter of the way down), sizes in points on a page 800 wide.
abstract final class MarkingJson {
  static const types = ['text', 'stamp', 'shape', 'pen', 'highlighter'];
  static const maxPoints = 2000;

  /// Widths of drawn lines, and the size of text and stamps.
  static const _width = (min: 0.5, max: 60.0);
  static const _size = (min: 1.0, max: 350.0);

  static const Map<String, Object?> point = {
    'type': 'array',
    'items': {'type': 'number', 'minimum': 0, 'maximum': 1},
    'minItems': 2,
    'maxItems': 2,
    'description': '[across, down], each 0–1 of the page',
  };
  static final color = Schema.string('"#RRGGBB"');
  static const size = {
    'type': 'number',
    'description':
        'Line width, or text or stamp size, in points on a page 800 wide',
  };
  static const opacity = {'type': 'number', 'minimum': 0.1, 'maximum': 1};

  /// The schema of one marking to add.
  static final Map<String, Object?> schema = {
    'type': 'object',
    'properties': {
      'page': Schema.integer('1-based', min: 1),
      'type': {'type': 'string', 'enum': types},
      'at': point,
      'to': point,
      'points': {
        'type': 'array',
        'maxItems': maxPoints,
        'items': point,
        'description': 'pen and highlighter: the line, point by point',
      },
      'text': Schema.text,
      'stamp_id': Schema.string('From search_stamps'),
      'shape': {
        'type': 'string',
        'enum': [for (final s in ShapeKind.values) s.name],
      },
      'color': color,
      'fill': Schema.string('"#RRGGBB" inside a closed shape, behind text'),
      'size': size,
      'opacity': opacity,
      'dashed': Schema.flag,
      'bold': Schema.flag,
      'italic': Schema.flag,
      'wrap_width': {
        'type': 'number',
        'description': 'text: wraps at this share of the page\'s width (0–1)',
      },
    },
    'required': ['page', 'type'],
  };

  static String _hex(Color c) {
    final rgb = c.toARGB32() & 0xFFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  static double _round(double v) => (v * 10000).roundToDouble() / 10000;

  /// [i], the [index]th on its page, as list_markings gives it; [aspect]
  /// is the page's.
  static Map<String, Object?> describe(
    InkItem i,
    int index,
    AnnotationLayer layer,
    double aspect, {
    bool points = false,
  }) {
    final box = i.boundsOn(aspect);
    final stamp = i.kind == InkKind.stamp ? stampById(i.text) : null;
    return {
      'index': index,
      'type': i.kind.name,
      'layer': layer.name,
      if (!layer.visible) 'hidden': true,
      if (i.kind == InkKind.text) 'text': i.text,
      if (i.kind == InkKind.stamp) 'stamp_id': i.text,
      if (stamp != null) 'stamp': stampLabel(stamp),
      'color': _hex(i.shownColor),
      'size': _round(i.width),
      if (i.opacity != 1) 'opacity': _round(i.opacity),
      if (i.style.dashed) 'dashed': true,
      'box': {
        'left': _round(box.left),
        'top': _round(box.top),
        'right': _round(box.right),
        'bottom': _round(box.bottom),
      },
      if (points && i.isStroke)
        'points': [
          for (final p in i.points) [_round(p.dx), _round(p.dy)],
        ],
    };
  }

  static Offset _point(Object? v, String key) {
    if (v case [final num x, final num y]
        when x >= 0 && x <= 1 && y >= 0 && y <= 1) {
      return Offset(x.toDouble(), y.toDouble());
    }
    throw ToolError('$key must be [across, down], each from 0 to 1');
  }

  static Offset _place(Map<String, Object?> m, String key) => m[key] == null
      ? throw ToolError('$key is required')
      : _point(m[key], key);

  /// The color in [key], if given.
  static Color? colorOf(Map<String, Object?> m, String key) {
    final v = m.text(key);
    if (v == null) return null;
    final hex = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch(v)?.group(1);
    if (hex == null) throw ToolError('$key must be a color like "#DC2626"');
    return Color(0xFF000000 | int.parse(hex, radix: 16));
  }

  static double? opacityOf(Map<String, Object?> m) =>
      m.number('opacity', min: 0.1, max: 1);

  /// The size for an item of [kind], if given.
  static double? sizeOf(Map<String, Object?> m, InkKind kind) {
    final r = switch (kind) {
      InkKind.text || InkKind.stamp => _size,
      InkKind.pen || InkKind.highlighter => _width,
    };
    return m.number('size', min: r.min, max: r.max);
  }

  /// The ink [m] asks for (a stamp the user drew can be several items), on
  /// [layer] of a page of [aspect].
  static List<InkItem> make(Map<String, Object?> m, int layer, double aspect) =>
      switch (m.requiredText('type')) {
        'text' => [_text(m, layer)],
        'stamp' => _stamp(m, layer, aspect),
        'shape' => [_shape(m, layer, aspect)],
        'pen' => [_stroke(m, layer, InkKind.pen)],
        'highlighter' => [_stroke(m, layer, InkKind.highlighter)],
        _ => throw ToolError('type must be one of ${types.join(', ')}'),
      };

  static InkItem _text(Map<String, Object?> m, int layer) {
    final wrap = m.number('wrap_width', min: 0.02, max: 1);
    return InkItem(
      kind: InkKind.text,
      layer: layer,
      color: colorOf(m, 'color') ?? InkColors.red,
      width: sizeOf(m, InkKind.text) ?? const TextLook().size,
      opacity: opacityOf(m) ?? 1,
      points: [_place(m, 'at')],
      text: m.requiredText('text'),
      style: InkStyle(
        bold: m.flag('bold'),
        italic: m.flag('italic'),
        fill: colorOf(m, 'fill'),
        boxWidth: wrap == null ? null : wrap * 800,
      ),
    );
  }

  static List<InkItem> _stamp(
    Map<String, Object?> m,
    int layer,
    double aspect,
  ) {
    final id = m.requiredText('stamp_id');
    if (stampById(id) == null) {
      throw ToolError('No stamp "$id". Use search_stamps.');
    }
    final size = sizeOf(m, InkKind.stamp);
    final opacity = opacityOf(m);
    final mine = id.startsWith(minePrefix);
    return [
      for (final i in stampInk(
        id,
        _place(m, 'at'),
        colorOf(m, 'color') ?? InkColors.black,
        layer,
        aspect: aspect,
      ))
        // A stamp the user drew keeps its own sizes.
        (mine ? i : _centred(i.copyWith(width: size), aspect)).withOpacity(
          opacity ?? i.opacity,
        ),
    ];
  }

  /// Stamp [i] with its middle where its point is: words hang from theirs,
  /// other stamps are centered on it already.
  static InkItem _centred(InkItem i, double aspect) {
    if (stampExtent(i.text, i.width) != null) return i;
    final s = textStampSize(i.text, i.width);
    return i.moved(-Offset(s.width / 1600, s.height / 1600 * aspect));
  }

  static InkItem _shape(Map<String, Object?> m, int layer, double aspect) {
    final name = m.requiredText('shape');
    final kind = ShapeKind.values.asNameMap()[name];
    if (kind == null) {
      final names = [for (final s in ShapeKind.values) s.name];
      throw ToolError('No shape "$name": ${names.join(', ')}');
    }
    final a = _place(m, 'at');
    final b = _place(m, 'to');
    if (a == b) throw ToolError('at and to must be apart');
    final color = colorOf(m, 'color');
    final fill = colorOf(m, 'fill');
    return const ShapeLook.starting()
        .copyWith(
          color: color == null ? null : () => color,
          size: sizeOf(m, InkKind.pen),
          opacity: opacityOf(m),
          dashed: m.flag('dashed'),
          fill: fill == null ? null : () => fill,
        )
        .ink(kind, a, b, layer: layer, aspect: aspect);
  }

  static InkItem _stroke(Map<String, Object?> m, int layer, InkKind kind) {
    final raw = m['points'];
    if (raw is! List || raw.isEmpty) {
      throw ToolError('points must list at least one place');
    }
    if (raw.length > maxPoints) throw ToolError('At most $maxPoints points');
    final highlighter = kind == InkKind.highlighter;
    return InkItem(
      kind: kind,
      layer: layer,
      color:
          colorOf(m, 'color') ??
          (highlighter ? InkColors.yellow : InkColors.red),
      width: sizeOf(m, kind) ?? (highlighter ? 14 : 2.5),
      opacity: opacityOf(m) ?? (highlighter ? 0.4 : 1),
      points: [for (final (i, p) in raw.indexed) _point(p, 'points[$i]')],
      style: InkStyle(dashed: !highlighter && m.flag('dashed')),
    );
  }
}
