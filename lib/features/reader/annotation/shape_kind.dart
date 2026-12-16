import '../../../core/l10n/l10n.dart';

/// What the Shapes tool draws, in the order its options show them: four to
/// a row.
enum ShapeKind {
  line,
  arrow,
  twoWay,
  curvedArrow,
  rectangle,
  rounded,
  ellipse,
  star,
  crescendo,
  diminuendo,
  slur,
  volta,
  bracket,
  brace,
  tick,
  cross;

  /// Closed shapes can be filled.
  bool get closed => switch (this) {
    rectangle || rounded || ellipse || star => true,
    _ => false,
  };

  /// The marks printed music uses: black to begin with.
  bool get musical => switch (this) {
    crescendo || diminuendo || slur || volta || bracket || brace => true,
    _ => false,
  };

  String label(AppLocalizations l10n) => switch (this) {
    line => l10n.annotationShapeLine,
    arrow => l10n.annotationShapeArrow,
    twoWay => l10n.annotationShapeTwoWay,
    curvedArrow => l10n.annotationShapeCurvedArrow,
    rectangle => l10n.annotationShapeBox,
    rounded => l10n.annotationShapeRounded,
    ellipse => l10n.annotationShapeCircle,
    star => l10n.annotationShapeStar,
    tick => l10n.annotationShapeTick,
    crescendo => l10n.annotationShapeCrescendo,
    diminuendo => l10n.annotationShapeDiminuendo,
    slur => l10n.annotationShapeSlur,
    brace => l10n.annotationShapeBrace,
    cross => l10n.annotationShapeCross,
    bracket => l10n.annotationShapeBracket,
    volta => l10n.annotationShapeVolta,
  };
}
