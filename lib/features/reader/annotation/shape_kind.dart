import '../../../core/l10n/l10n.dart';

/// What the Shapes tool draws, in the order its options show them.
enum ShapeKind {
  line(ShapeGroup.lines),
  arrow(ShapeGroup.lines),
  twoWay(ShapeGroup.lines),
  dashed(ShapeGroup.lines),
  rectangle(ShapeGroup.outlines),
  rounded(ShapeGroup.outlines),
  ellipse(ShapeGroup.outlines),
  tick(ShapeGroup.outlines),
  crescendo(ShapeGroup.music),
  diminuendo(ShapeGroup.music),
  slur(ShapeGroup.music),
  bracket(ShapeGroup.music),
  volta(ShapeGroup.music);

  const ShapeKind(this.group);

  /// The heading it's shown under.
  final ShapeGroup group;

  String label(AppLocalizations l10n) => switch (this) {
    line => l10n.annotationShapeLine,
    arrow => l10n.annotationShapeArrow,
    twoWay => l10n.annotationShapeTwoWay,
    dashed => l10n.annotationShapeDashed,
    rectangle => l10n.annotationShapeBox,
    rounded => l10n.annotationShapeRounded,
    ellipse => l10n.annotationShapeCircle,
    tick => l10n.annotationShapeTick,
    crescendo => l10n.annotationShapeCrescendo,
    diminuendo => l10n.annotationShapeDiminuendo,
    slur => l10n.annotationShapeSlur,
    bracket => l10n.annotationShapeBracket,
    volta => l10n.annotationShapeVolta,
  };
}

/// The headings of the Shapes tool's options.
enum ShapeGroup {
  lines,
  outlines,
  music;

  String label(AppLocalizations l10n) => switch (this) {
    lines => l10n.annotationShapesLines,
    outlines => l10n.annotationShapesOutlines,
    music => l10n.annotationShapesMusic,
  };
}
