import 'dart:typed_data';

import '../../../../core/pdf/pdf_text.dart';

/// A Word document as read from a .docx file, ready to print: the page
/// set-up and the body's paragraphs, tables and page breaks. Sizes are in
/// PDF points (1/72 inch).
class DocxDocument {
  const DocxDocument({
    this.title = '',
    this.pageWidth = 612,
    this.pageHeight = 792,
    this.margins = const DocMargins(72, 72, 72, 72),
    this.blocks = const [],
  });

  /// From the document's properties, else its Title paragraph ('' : none).
  final String title;
  final double pageWidth;
  final double pageHeight;
  final DocMargins margins;
  final List<DocBlock> blocks;
}

class DocMargins {
  const DocMargins(this.left, this.top, this.right, this.bottom);

  final double left;
  final double top;
  final double right;
  final double bottom;
}

/// One block of the body.
sealed class DocBlock {
  const DocBlock();
}

enum DocAlign { left, center, right, justify }

/// A paragraph: its runs of text and pictures, and how it's set.
class DocParagraph extends DocBlock {
  const DocParagraph(
    this.inlines, {
    this.align = DocAlign.left,
    this.indentLeft = 0,
    this.indentRight = 0,
    this.firstLine = 0,
    this.spaceBefore = 0,
    this.spaceAfter = 0,
    this.lineSpacing = 1,
    this.label = '',
    this.markStyle = const DocRunStyle(),
  });

  final List<DocInline> inlines;
  final DocAlign align;

  /// The whole paragraph's indents, and the first line's extra indent
  /// (negative: hanging).
  final double indentLeft;
  final double indentRight;
  final double firstLine;
  final double spaceBefore;
  final double spaceAfter;

  /// Line spacing as a multiple of single spacing.
  final double lineSpacing;

  /// A list item's bullet or number ("•", "3.", "b)"), set in the
  /// hanging indent ('' : not a list item).
  final String label;

  /// The paragraph mark's style: the label's, and an empty paragraph's
  /// height.
  final DocRunStyle markStyle;

  /// This paragraph with no space above or below it.
  DocParagraph tight({bool before = false, bool after = false}) => DocParagraph(
    inlines,
    align: align,
    indentLeft: indentLeft,
    indentRight: indentRight,
    firstLine: firstLine,
    spaceBefore: before ? 0 : spaceBefore,
    spaceAfter: after ? 0 : spaceAfter,
    lineSpacing: lineSpacing,
    label: label,
    markStyle: markStyle,
  );

  /// No text and no pictures.
  bool get isEmpty => inlines.every(
    (i) => switch (i) {
      DocText(:final text) => text.trim().isEmpty,
      DocLineBreak() => true,
      DocImage() || DocPicture() => false,
    },
  );
}

/// A table, row by row. Every row has cells spanning the table's grid
/// columns, whose widths are [columns] (relative).
class DocTable extends DocBlock {
  const DocTable(this.columns, this.rows, {this.borders = false});

  final List<double> columns;
  final List<List<DocCell>> rows;

  /// Ruled: lines around and between the cells.
  final bool borders;
}

class DocCell {
  const DocCell(this.blocks, {this.span = 1});

  final List<DocBlock> blocks;

  /// How many grid columns it covers.
  final int span;
}

/// A hard page break.
class DocPageBreak extends DocBlock {
  const DocPageBreak();
}

/// Something inside a paragraph.
sealed class DocInline {
  const DocInline();
}

class DocText extends DocInline {
  const DocText(this.text, this.style);

  final String text;
  final DocRunStyle style;
}

/// A line break inside a paragraph.
class DocLineBreak extends DocInline {
  const DocLineBreak();
}

/// How much of a picture is cut off at each side, as fractions of its
/// whole width and height (below 0: room added there).
typedef DocCrop = ({double left, double top, double right, double bottom});

/// A picture, as PNG or JPEG bytes, at its size on the page.
class DocImage extends DocInline {
  const DocImage(this.bytes, this.width, this.height, {this.crop});

  final Uint8List bytes;
  final double width;
  final double height;

  /// The part of the picture shown at that size; all of it when null.
  final DocCrop? crop;
}

/// Text drawn beforehand, which the bundled fonts can't print.
class DocPicture extends DocInline {
  const DocPicture(this.picture);

  final TextPicture picture;
}

/// The typeface family a run maps to among the fonts the app bundles.
enum DocFace { sans, serif, mono }

enum DocVertical { baseline, superscript, subscript }

/// How a run of text looks.
class DocRunStyle {
  const DocRunStyle({
    this.size = 11,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strike = false,
    this.color,
    this.highlight,
    this.face = DocFace.sans,
    this.vertical = DocVertical.baseline,
    this.caps = false,
  });

  /// In points.
  final double size;
  final bool bold;
  final bool italic;
  final bool underline;
  final bool strike;

  /// 0xRRGGBB (null: black).
  final int? color;

  /// Background, 0xRRGGBB (null: none).
  final int? highlight;
  final DocFace face;
  final DocVertical vertical;

  /// Printed in capitals.
  final bool caps;
}
