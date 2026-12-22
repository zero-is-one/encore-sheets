import 'package:material_ui/material_ui.dart';

import '../reader_models.dart';
import '../settings/general_settings.dart';

/// How [ScoreView] lays pages out and turns them, beyond one page or two:
/// the fit, half-page turns and alternate two-page turns.
@immutable
class ScoreLayout {
  const ScoreLayout({
    this.fit = FitMode.page,
    this.halfView = false,
    this.half = false,
    this.alternate = false,
    this.halfTurns = false,
    this.tallPage = false,
    this.advance = PageAdvance.visible,
    this.scrollStep = ScrollStep.most,
    this.splitOf,
    this.stopsAt,
  });

  /// How a single page (turned one at a time) fits the screen. Fit width
  /// comes through [tallPage] when the page runs past the screen.
  final FitMode fit;

  /// A single page drawn as wide as the screen and taller than it (Fit
  /// width on a screen wider than the page's shape): it starts at its
  /// top, and a turn first moves down the rest of it.
  final bool tallPage;

  /// Half page view: each turn changes half a page.
  final bool halfView;

  /// In [halfView], half-way through a turn: the next page's top shows
  /// over this page's bottom.
  final bool half;

  /// Two pages, turned one side at a time: even pages on the left, odd on
  /// the right.
  final bool alternate;

  /// Scrolling, or a [tallPage]: turns also stop at each page's split
  /// line.
  final bool halfTurns;

  /// How far a turn moves two pages side by side: both, or one.
  final PageAdvance advance;

  /// How far a turn scrolls where the music runs past the screen.
  final ScrollStep scrollStep;

  /// Each page's half-page split, as a fraction of its height.
  final double Function(int page)? splitOf;

  /// Whether turns stop at a page's split; every page when null.
  final bool Function(int page)? stopsAt;

  double split(int page) => splitOf?.call(page) ?? 0.5;

  /// [page]'s split, or null when turns don't stop there.
  double? stopOf(int page) => stopsAt?.call(page) ?? true ? split(page) : null;
}

/// One page's remembered zoom: its scale, and its offset as fractions of
/// the view's width and height (so it survives a resize).
@immutable
class PageZoom {
  const PageZoom(this.scale, this.dx, this.dy);

  /// [m] (a pan and an even scale) in a view [size] big.
  factory PageZoom.of(Matrix4 m, Size size) {
    final t = m.getTranslation();
    return PageZoom(m.getMaxScaleOnAxis(), t.x / size.width, t.y / size.height);
  }

  /// From its JSON form, `[scale, dx, dy]`; null if malformed.
  static PageZoom? fromJson(Object? j) => switch (j) {
    [final num s, final num x, final num y] => PageZoom(
      s.toDouble(),
      x.toDouble(),
      y.toDouble(),
    ),
    _ => null,
  };

  final double scale;
  final double dx;
  final double dy;

  List<double> toJson() => [scale, dx, dy];

  Matrix4 matrix(Size size) => Matrix4.identity()
    ..translateByDouble(dx * size.width, dy * size.height, 0, 1)
    // In depth too: a scale is read as the largest of the three.
    ..scaleByDouble(scale, scale, scale, 1);
}
