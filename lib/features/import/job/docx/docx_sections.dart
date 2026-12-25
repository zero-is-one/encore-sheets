import 'package:xml/xml.dart';

import 'docx_styles.dart';

/// The `w:sectPr` elements in [body] that end a section with a page break:
/// those before a section that starts on a new page, as they do unless
/// they say otherwise.
Set<XmlElement> sectionPageEnds(XmlElement body) {
  // Each holds how its own section starts, and sits in its last paragraph
  // (the last section's: at the end of the body).
  final ends = [
    for (final e in body.descendantElements)
      if (e.localName == 'sectPr' &&
          e.parentElement?.localName != 'sectPrChange')
        e,
  ];
  return {
    for (var i = 0; i < ends.length - 1; i++)
      if (!const {
        'continuous',
        'nextColumn',
      }.contains(xVal(xChild(ends[i + 1], 'type'))))
        ends[i],
  };
}
