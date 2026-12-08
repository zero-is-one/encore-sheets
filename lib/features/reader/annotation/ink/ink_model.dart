import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../../../core/library/library.dart';
import '../../../../core/pdf/page_shape.dart';
import '../../../../core/storage/app_storage.dart';
import '../stamps/stamps.dart';
import 'ink_json.dart';
import 'ink_page_space.dart';
import 'ink_style.dart';
import 'ink_text_metrics.dart';

export 'ink_style.dart';

/// What an ink item is.
enum InkKind { pen, highlighter, text, stamp }

/// One mark on a page, in page fractions (0–1 across and down) so it
/// stays put at any zoom. A pen or highlighter stroke has [points] (and
/// [pressures] and [tilts], 0–1, one per point, when drawn with a stylus);
/// text and stamps sit at the first point with their [text].
@immutable
class InkItem {
  const InkItem({
    required this.kind,
    required this.layer,
    required this.color,
    required this.width,
    required this.points,
    this.opacity = 1,
    this.pressures = const [],
    this.tilts = const [],
    this.text = '',
    this.style = InkStyle.plain,
  });

  final InkKind kind;

  /// Index of the layer it's on (see `AnnotationSession.layers`).
  final int layer;
  final Color color;

  /// Line width (strokes) or font size (text, stamps), in points on a page
  /// 800 wide; scaled with the page.
  final double width;
  final double opacity;
  final List<Offset> points;
  final List<double> pressures;

  /// Stylus tilt, 0 (upright) to 1 (flat), one per point, when drawn with
  /// a stylus and Settings › Stylus › Tilt on; shades pen strokes.
  final List<double> tilts;
  final String text;

  /// Dashes, a highlighted box, or text's face and frame.
  final InkStyle style;

  bool get isStroke => kind == InkKind.pen || kind == InkKind.highlighter;

  /// Rough bounds in fractions of a Letter-shaped page: the frame saved
  /// stamps are kept in ([boundsOn] for a page of another shape).
  Rect get bounds => boundsOn(letterAspect);

  /// Rough bounds in page fractions on a page of [aspect] (width over
  /// height). Sizes are in points on a page 800 wide, so how far down the
  /// page a glyph or text reaches depends on the page's shape.
  Rect boundsOn(double aspect) {
    if (points.isEmpty) return Rect.zero;
    if (!isStroke) {
      final p = points.first;
      // A glyph, cue or framed stamp: its ink box, centred on its point.
      final e = kind == InkKind.stamp ? stampExtent(text, width) : null;
      if (e != null) {
        return Rect.fromCenter(
          center: p,
          width: e.width / 800,
          height: e.height / 800 * aspect,
        ).inflate(2 / 800);
      }
      // Text: its box, measured in its face, so it fits in any script.
      final s = inkTextSize(text, width, style);
      return Rect.fromLTWH(p.dx, p.dy, s.width / 800, s.height / 800 * aspect);
    }
    if (style.box) return Rect.fromPoints(points.first, points.last);
    var r = Rect.fromPoints(points.first, points.first);
    for (final p in points) {
      r = r.expandToInclude(Rect.fromPoints(p, p));
    }
    return r.inflate(width / 800);
  }

  InkItem onLayer(int l) => InkItem(
    kind: kind,
    layer: l,
    color: color,
    width: width,
    opacity: opacity,
    points: points,
    pressures: pressures,
    tilts: tilts,
    text: text,
    style: style,
  );

  InkItem recoloured(Color c) => InkItem(
    kind: kind,
    layer: layer,
    color: c,
    width: width,
    opacity: opacity,
    points: points,
    pressures: pressures,
    tilts: tilts,
    text: text,
    style: style,
  );

  InkItem withOpacity(double o) => InkItem(
    kind: kind,
    layer: layer,
    color: color,
    width: width,
    opacity: o,
    points: points,
    pressures: pressures,
    tilts: tilts,
    text: text,
    style: style,
  );

  /// Grown by [factor] around [about] (page fractions): its points spread
  /// out from there and its line width or font size grows with them.
  InkItem scaled(double factor, Offset about) => InkItem(
    kind: kind,
    layer: layer,
    color: color,
    width: width * factor,
    opacity: opacity,
    points: [for (final p in points) about + (p - about) * factor],
    pressures: pressures,
    tilts: tilts,
    text: text,
    style: _styleScaled(factor),
  );

  /// Its style with a text box and border grown by [factor] along with
  /// the font.
  InkStyle _styleScaled(double factor) {
    if (kind != InkKind.text || factor == 1) return style;
    double? by(double? v) => v == null ? null : v * factor;
    return style.copyWith(
      boxWidth: () => by(style.boxWidth),
      boxHeight: () => by(style.boxHeight),
      borderWidth: () => by(style.borderWidth),
    );
  }

  /// A copy with the given parts changed.
  InkItem copyWith({
    Color? color,
    double? width,
    double? opacity,
    List<Offset>? points,
    String? text,
    InkStyle? style,
  }) => InkItem(
    kind: kind,
    layer: layer,
    color: color ?? this.color,
    width: width ?? this.width,
    opacity: opacity ?? this.opacity,
    points: points ?? this.points,
    pressures: pressures,
    tilts: tilts,
    text: text ?? this.text,
    style: style ?? this.style,
  );

  /// With each point put through [point] and its line width or font size
  /// multiplied by [widthBy].
  InkItem mapped(Offset Function(Offset p) point, {double widthBy = 1}) =>
      InkItem(
        kind: kind,
        layer: layer,
        color: color,
        width: width * widthBy,
        opacity: opacity,
        points: [for (final p in points) point(p)],
        pressures: pressures,
        tilts: tilts,
        text: text,
        style: _styleScaled(widthBy),
      );

  InkItem moved(Offset by) => InkItem(
    kind: kind,
    layer: layer,
    color: color,
    width: width,
    opacity: opacity,
    points: [for (final p in points) p + by],
    pressures: pressures,
    tilts: tilts,
    text: text,
    style: style,
  );
}

/// The ink on every page of one score ([of]), with undo and redo. Saved to
/// `ink/<id>.json` after every change.
class ScoreInk extends ChangeNotifier {
  ScoreInk._(this.id);

  static final _all = <int, ScoreInk>{};

  static ScoreInk of(int id) => _all.putIfAbsent(id, () {
    final ink = ScoreInk._(id);
    final json = AppStorage.read('ink/$id');
    if (json != null) {
      inkFromJson(ink.pages, json);
      ink.sheetSpace = json[pageSpaceKey] != pageSpaceValue;
    }
    return ink;
  });

  /// Forgets loaded ink (after a restore).
  static void clearCache() => _all.clear();

  final int id;

  /// Positions saved as fractions of the old Letter-shaped page box, not
  /// of the page: ink saved before pages had their own shapes, until
  /// `toPageSpace` converts it.
  bool sheetSpace = false;

  /// Each page's width over height (0-based), once the score is open:
  /// for converting a layer file saved before pages had their own shapes.
  double Function(int page)? aspectOf;

  /// Page [page]'s width over height (0-based); Letter until known.
  double aspectOn(int page) => aspectOf?.call(page) ?? letterAspect;

  /// Items on each 0-based page, oldest first.
  final Map<int, List<InkItem>> pages = {};

  final List<_Edit> _undo = [];
  final List<_Edit> _redo = [];

  List<InkItem> on(int page) => pages[page] ?? const [];

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
  bool get isEmpty => pages.values.every((l) => l.isEmpty);

  /// Replaces page [page]'s items with [items], as one undoable step. With
  /// [join] the change folds into the last step if it was on this page,
  /// so one eraser drag undoes in one go.
  void setPage(int page, List<InkItem> items, {bool join = false}) {
    final last = _undo.lastOrNull;
    if (join && last != null && last.page == page) {
      _undo.removeLast();
      _undo.add(_Edit(page, last.before, [...items]));
    } else {
      _undo.add(_Edit(page, [...on(page)], [...items]));
    }
    _redo.clear();
    _put(page, items);
  }

  void add(int page, InkItem item) => setPage(page, [...on(page), item]);

  void undo() {
    final e = _undo.isEmpty ? null : _undo.removeLast();
    if (e == null) return;
    _redo.add(e);
    _put(e.page, e.before);
  }

  void redo() {
    final e = _redo.isEmpty ? null : _redo.removeLast();
    if (e == null) return;
    _undo.add(e);
    _put(e.page, e.after);
  }

  /// Steps taken since [mark] (a [checkpoint]); for Discard changes.
  int checkpoint() => _undo.length;

  /// Undoes back to [mark] and forgets those steps.
  void revertTo(int mark) {
    while (_undo.length > mark) {
      undo();
    }
    _redo.clear();
    notifyListeners();
  }

  /// Removes every item on [layer] (all pages), as one step per page.
  void clearLayer(int layer) {
    for (final p in [...pages.keys]) {
      final kept = [
        for (final i in on(p))
          if (i.layer != layer) i,
      ];
      if (kept.length != on(p).length) setPage(p, kept);
    }
  }

  /// Repaints (after layers are shown, hidden or renamed).
  void touch() => notifyListeners();

  /// Copies every item on layer [from] onto layer [to].
  void copyLayer(int from, int to) {
    for (final p in [...pages.keys]) {
      final copies = [
        for (final i in on(p))
          if (i.layer == from) i.onLayer(to),
      ];
      if (copies.isNotEmpty) setPage(p, [...on(p), ...copies]);
    }
  }

  /// Layer [layer]'s ink, for sharing as a `.encorelayer` file. Version 2
  /// holds page fractions; version 1, fractions of the old Letter-shaped
  /// page box.
  Map<String, Object?> exportLayer(int layer, String name) => {
    'format': 'encorelayer',
    'version': 2,
    'name': name,
    'pages': inkToJson({
      for (final e in pages.entries)
        e.key: [
          for (final i in e.value)
            if (i.layer == layer) i,
        ],
    }),
  };

  /// Adds a shared layer's ink (see [exportLayer]) onto layer [layer].
  void importLayer(Map<String, Object?> json, int layer) {
    var read = <int, List<InkItem>>{};
    inkFromJson(read, ((json['pages'] as Map?) ?? const {}).cast());
    final aspect = aspectOf;
    if (((json['version'] as num?) ?? 1) < 2 && aspect != null) {
      read = inkToPageSpace(read, aspect);
    }
    for (final e in read.entries) {
      setPage(e.key, [...on(e.key), for (final i in e.value) i.onLayer(layer)]);
    }
  }

  /// Every page's ink replaced by [converted] (page fractions), saved,
  /// with no undo back past it.
  void replaceAll(Map<int, List<InkItem>> converted) {
    pages
      ..clear()
      ..addAll(converted);
    sheetSpace = false;
    _undo.clear();
    _redo.clear();
    _save();
  }

  /// As saved: the items, and whether they're in page fractions.
  Map<String, Object?> toJson() => {
    ...inkToJson(pages),
    if (!sheetSpace) pageSpaceKey: pageSpaceValue,
  };

  /// Moves page indexes after a page edit: [order] lists, for each new
  /// page, the old page it came from (null for an inserted page).
  void remapPages(List<int?> order) {
    final old = Map.of(pages);
    pages.clear();
    for (final (i, from) in order.indexed) {
      if (from != null && old[from] != null) pages[i] = old[from]!;
    }
    _undo.clear();
    _redo.clear();
    _save();
  }

  void _put(int page, List<InkItem> items) {
    pages[page] = items;
    _save();
  }

  void _save() {
    AppStorage.write('ink/$id', toJson());
    // The library marks scores with ink.
    final s = Library.shared.tryById(id);
    if (s != null && s.annotated == isEmpty) {
      Library.shared.update(s.copyWith(annotated: !isEmpty));
    }
    notifyListeners();
  }
}

class _Edit {
  _Edit(this.page, this.before, this.after);

  final int page;
  final List<InkItem> before;
  final List<InkItem> after;
}
