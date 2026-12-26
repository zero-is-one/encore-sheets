import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/widgets.dart' as pw;
import 'package:xml/xml.dart';

import 'docx_model.dart';
import 'docx_numbering.dart';
import 'docx_sections.dart';
import 'docx_styles.dart';
import 'docx_symbols.dart';

/// A file that isn't a readable Word document.
class DocxFormatException implements Exception {
  const DocxFormatException(this.message);

  final String message;

  @override
  String toString() => 'DocxFormatException: $message';
}

/// Reads a .docx file: the main document's text, lists, tables and
/// pictures, with its styles applied. Headers, footers, comments, text
/// boxes and tracked deletions are left out. Throws [DocxFormatException].
DocxDocument parseDocx(Uint8List bytes) {
  final Archive zip;
  try {
    zip = ZipDecoder().decodeBytes(bytes);
  } on Object {
    throw const DocxFormatException('not a zip');
  }
  return _Reader(zip).read();
}

class _Reader {
  _Reader(this.zip);

  final Archive zip;
  late final DocxStyles styles;
  late final DocxNumbering numbering;
  final rels = <String, String>{};
  var mainPath = 'word/document.xml';
  var titleParagraph = '';

  /// The sections' ends after which a new page starts.
  var pageEnds = const <XmlElement>{};

  XmlDocument? xml(String path) {
    final f = zip.findFile(path);
    if (f == null) return null;
    try {
      return XmlDocument.parse(utf8.decode(f.content, allowMalformed: true));
    } on Object {
      return null;
    }
  }

  /// The folder of [path], with a trailing slash ('' at the top).
  static String folderOf(String path) =>
      path.contains('/') ? path.substring(0, path.lastIndexOf('/') + 1) : '';

  /// [target] relative to [folder], with "../" resolved.
  static String resolve(String folder, String target) {
    if (target.startsWith('/')) return target.substring(1);
    final parts = [
      ...folder.split('/').where((p) => p.isNotEmpty),
      ...target.split('/'),
    ];
    final out = <String>[];
    for (final p in parts) {
      if (p == '..') {
        if (out.isNotEmpty) out.removeLast();
      } else if (p.isNotEmpty && p != '.') {
        out.add(p);
      }
    }
    return out.join('/');
  }

  DocxDocument read() {
    if (xml('_rels/.rels')?.rootElement case final top?) {
      for (final r in xChildren(top, 'Relationship')) {
        if ((xAttr(r, 'Type') ?? '').endsWith('/officeDocument')) {
          mainPath = resolve('', xAttr(r, 'Target') ?? mainPath);
        }
      }
    }
    final main = xml(mainPath)?.rootElement;
    final body = xChild(main, 'body');
    if (main == null || body == null) {
      throw const DocxFormatException('no document body');
    }
    final folder = folderOf(mainPath);
    final relsPath = '${folder}_rels/${mainPath.substring(folder.length)}.rels';
    final relsRoot = xml(relsPath)?.rootElement;
    final parts = <String, String>{};
    if (relsRoot != null) {
      for (final r in xChildren(relsRoot, 'Relationship')) {
        final id = xAttr(r, 'Id');
        final target = xAttr(r, 'Target');
        if (target == null || xAttr(r, 'TargetMode') == 'External') continue;
        final path = resolve(folder, target);
        if (id != null) rels[id] = path;
        parts[(xAttr(r, 'Type') ?? '').split('/').last] = path;
      }
    }
    styles = DocxStyles.parse(xml(parts['styles'] ?? '${folder}styles.xml'));
    numbering = DocxNumbering.parse(
      xml(parts['numbering'] ?? '${folder}numbering.xml'),
    );
    pageEnds = sectionPageEnds(body);
    final blocks = this.blocks(body);
    final sect = xChild(body, 'sectPr');
    final size = xChild(sect, 'pgSz');
    final margin = xChild(sect, 'pgMar');
    double page(String side, double fallback) =>
        twips(xAttr(margin, side)) ?? fallback;
    var width = twips(xAttr(size, 'w')) ?? 612;
    var height = twips(xAttr(size, 'h')) ?? 792;
    if (width < 72 || height < 72) (width, height) = (612, 792);
    final core = xml('docProps/core.xml')?.rootElement;
    final title = core == null ? null : xFind(core, 'title')?.innerText.trim();
    return DocxDocument(
      title: (title?.isNotEmpty ?? false) ? title! : titleParagraph,
      pageWidth: width,
      pageHeight: height,
      margins: DocMargins(
        page('left', 72).clamp(0, width / 3),
        page('top', 72).clamp(0, height / 3),
        page('right', 72).clamp(0, width / 3),
        page('bottom', 72).clamp(0, height / 3),
      ),
      blocks: blocks,
    );
  }

  /// The blocks of a body, table cell or content control.
  List<DocBlock> blocks(XmlElement parent) {
    final out = <DocBlock>[];
    String? lastStyle;
    var lastContextual = false;
    var sectionEnded = false;
    void add(XmlElement e) {
      switch (e.name.local) {
        case 'p':
          final (style, contextual, made) = paragraph(e);
          // Contextual spacing: none between paragraphs of one style.
          if (contextual && lastContextual && style == lastStyle) {
            final i = out.lastIndexWhere((b) => b is DocParagraph);
            if (i >= 0) out[i] = (out[i] as DocParagraph).tight(after: true);
            if (made.firstOrNull case final DocParagraph first) {
              made[0] = first.tight(before: true);
            }
          }
          // It already starts a page.
          if (sectionEnded &&
              out.last is DocPageBreak &&
              made.first is DocPageBreak) {
            made.removeAt(0);
          }
          out.addAll(made);
          (lastStyle, lastContextual) = (style, contextual);
          sectionEnded = pageEnds.contains(xChild(xChild(e, 'pPr'), 'sectPr'));
          if (sectionEnded && out.last is! DocPageBreak) {
            out.add(const DocPageBreak());
          }
        case 'tbl':
          out.add(table(e));
          (lastStyle, lastContextual) = (null, false);
        case 'sdt':
          xChild(e, 'sdtContent')?.childElements.forEach(add);
        case 'customXml' || 'ins' || 'moveTo':
          e.childElements.forEach(add);
        case 'AlternateContent':
          final pick = xChild(e, 'Choice') ?? xChild(e, 'Fallback');
          pick?.childElements.forEach(add);
      }
    }

    parent.childElements.forEach(add);
    return out;
  }

  /// One `w:p`, as one or more paragraphs split at hard page breaks: its
  /// style id, whether it has contextual spacing, and the blocks.
  (String?, bool, List<DocBlock>) paragraph(XmlElement p) {
    final pPr = xChild(p, 'pPr');
    final styleId = xVal(xChild(pPr, 'pStyle')) ?? styles.defaultParagraph;
    final styled = styles.defaultPara.over(styles.para(styleId));
    final own = ParaProps.read(pPr);
    var para = styled.over(own);
    final runBase = styles.defaultRun.over(styles.run(styleId));
    var mark = runBase.over(RunProps.read(xChild(pPr, 'rPr')));
    var label = '';
    final numId = para.numId ?? 0;
    if (numId > 0) {
      final item = numbering.next(numId, para.level ?? 0);
      if (item != null) {
        label = item.label;
        // The list's indents sit between the style and the paragraph's own.
        para = styled.over(item.para).over(own);
        mark = mark.over(item.run);
      }
    }
    final segments = <List<DocInline>>[[]];
    inlines(p, runBase, segments);
    if (styles.name(styleId) == 'title' && titleParagraph.isEmpty) {
      titleParagraph = segments
          .expand((s) => s)
          .whereType<DocText>()
          .map((t) => t.text)
          .join()
          .trim();
    }
    final markStyle = mark.style;
    final spacing =
        para.lineMultiple ??
        (para.lineExact != null
            ? para.lineExact! / (markStyle.size * 1.17)
            : 1.0);
    final out = <DocBlock>[
      if (para.pageBreakBefore ?? false) const DocPageBreak(),
    ];
    for (final (i, segment) in segments.indexed) {
      if (i > 0) out.add(const DocPageBreak());
      final last = i == segments.length - 1;
      // A page break at the paragraph's very end leaves no empty paragraph.
      if (i > 0 && last && segment.isEmpty) break;
      out.add(
        DocParagraph(
          segment,
          align: para.align ?? DocAlign.left,
          indentLeft: (para.indentLeft ?? 0).clamp(0, 500),
          indentRight: (para.indentRight ?? 0).clamp(0, 500),
          firstLine: (para.firstLine ?? 0).clamp(-500, 500),
          spaceBefore: i == 0 ? (para.spaceBefore ?? 0).clamp(0, 200) : 0,
          spaceAfter: last ? (para.spaceAfter ?? 0).clamp(0, 200) : 0,
          lineSpacing: spacing.clamp(0.5, 4),
          label: i == 0 ? label : '',
          markStyle: markStyle,
        ),
      );
    }
    return (styleId, para.contextual ?? false, out);
  }

  /// Adds the runs inside [e] to [into]'s last segment; a page break
  /// starts a new segment.
  void inlines(XmlElement e, RunProps base, List<List<DocInline>> into) {
    for (final c in e.childElements) {
      switch (c.name.local) {
        case 'r':
          run(c, base, into);
        case 'hyperlink' ||
            'ins' ||
            'smartTag' ||
            'fldSimple' ||
            'customXml' ||
            'moveTo' ||
            'dir' ||
            'bdo':
          inlines(c, base, into);
        case 'sdt':
          if (xChild(c, 'sdtContent') case final content?) {
            inlines(content, base, into);
          }
        case 'AlternateContent':
          if (xChild(c, 'Choice') ?? xChild(c, 'Fallback') case final pick?) {
            inlines(pick, base, into);
          }
      }
    }
  }

  void run(XmlElement r, RunProps base, List<List<DocInline>> into) {
    final rPr = xChild(r, 'rPr');
    final props = base
        .over(styles.run(xVal(xChild(rPr, 'rStyle'))))
        .over(RunProps.read(rPr));
    if (props.hidden ?? false) return;
    final style = props.style;
    void add(DocInline i) => into.last.add(i);
    void content(XmlElement parent) {
      for (final c in parent.childElements) {
        switch (c.name.local) {
          case 't':
            add(DocText(c.innerText, style));
          case 'tab' || 'ptab':
            add(DocText('    ', style));
          case 'br' when xAttr(c, 'type') == 'page':
            into.add([]);
          case 'br' || 'cr':
            add(const DocLineBreak());
          case 'noBreakHyphen':
            add(DocText('-', style));
          case 'sym':
            final code = int.tryParse(xAttr(c, 'char') ?? '', radix: 16);
            if (code != null) add(DocText(symbolText(code), style));
          case 'ruby':
            // The words, without the reading above them.
            if (xChild(c, 'rubyBase') case final words?) {
              inlines(words, base, into);
            }
          case 'drawing':
            if (picture(c) case final image?) add(image);
          case 'pict' || 'object':
            if (vmlPicture(c) case final image?) add(image);
          case 'AlternateContent':
            if (xChild(c, 'Choice') ?? xChild(c, 'Fallback') case final pick?) {
              content(pick);
            }
        }
      }
    }

    content(r);
  }

  /// A DrawingML picture (`w:drawing`), at its size on the page.
  DocImage? picture(XmlElement drawing) {
    final blip = xFind(drawing, 'blip');
    final extent = xFind(drawing, 'extent');
    final cx = double.tryParse(xAttr(extent, 'cx') ?? '');
    final cy = double.tryParse(xAttr(extent, 'cy') ?? '');
    final id = xAttr(blip, 'embed');
    if (id == null) return null;
    final bytes = imageBytes(id);
    if (bytes == null) return null;
    // 12700 EMUs to the point.
    return _sized(
      bytes.$1,
      bytes.$2,
      cx == null ? null : cx / 12700,
      cy == null ? null : cy / 12700,
      _crop((side) {
        final v = xAttr(xChild(blip?.parentElement, 'srcRect'), side[0]);
        // Thousandths of a percent, or a percentage.
        final n = double.tryParse(v?.replaceFirst('%', '') ?? '');
        return n == null ? null : n / (v!.endsWith('%') ? 100 : 100000);
      }),
    );
  }

  /// The crop whose sides [read] gives ('left', 'top', 'right' and
  /// 'bottom'); null when nothing is cut off, or everything is.
  static DocCrop? _crop(double? Function(String side) read) {
    final crop = (
      left: read('left') ?? 0,
      top: read('top') ?? 0,
      right: read('right') ?? 0,
      bottom: read('bottom') ?? 0,
    );
    if (crop == (left: 0.0, top: 0.0, right: 0.0, bottom: 0.0)) return null;
    final whole = 1 - crop.left - crop.right > 0.001;
    return whole && 1 - crop.top - crop.bottom > 0.001 ? crop : null;
  }

  /// A VML picture (`w:pict`, older documents): its image and the size
  /// its shape's style gives.
  DocImage? vmlPicture(XmlElement pict) {
    final data = xFind(pict, 'imagedata');
    final id = xAttr(data, 'id');
    if (data == null || id == null) return null;
    final bytes = imageBytes(id);
    if (bytes == null) return null;
    final shape = data.parentElement;
    final style = xAttr(shape, 'style') ?? '';
    double? measure(String key) {
      final m = RegExp('$key:\\s*([\\d.]+)(pt|in|px|cm|mm)?').firstMatch(style);
      final n = double.tryParse(m?.group(1) ?? '');
      if (n == null) return null;
      return switch (m!.group(2)) {
        'in' => n * 72,
        'px' => n * 0.75,
        'cm' => n * 72 / 2.54,
        'mm' => n * 72 / 25.4,
        _ => n,
      };
    }

    return _sized(
      bytes.$1,
      bytes.$2,
      measure('width'),
      measure('height'),
      _crop((side) {
        final v = xAttr(data, 'crop$side');
        // A fraction, or 65536ths of the picture.
        final n = double.tryParse(v?.replaceFirst('f', '') ?? '');
        return n == null ? null : n / (v!.endsWith('f') ? 65536 : 1);
      }),
    );
  }

  /// The picture behind relationship [id] as PNG or JPEG, with its pixel
  /// size; null for formats that can't be shown (EMF, WMF, SVG…).
  (Uint8List, img.Image?)? imageBytes(String id) {
    final path = rels[id];
    final f = path == null ? null : zip.findFile(path);
    if (f == null) return null;
    final b = Uint8List.fromList(f.content);
    final isJpeg = b.length > 2 && b[0] == 0xFF && b[1] == 0xD8;
    final isPng = b.length > 4 && b[0] == 0x89 && b[1] == 0x50;
    try {
      if (isJpeg) {
        // Throws on a damaged one, which would stop the whole document.
        pw.MemoryImage(b);
        return (b, null);
      }
      final decoded = img.decodeImage(b);
      if (decoded == null) return null;
      return (isPng ? b : img.encodePng(decoded), decoded);
    } on Object {
      return null;
    }
  }

  DocImage? _sized(
    Uint8List bytes,
    img.Image? decoded,
    double? w,
    double? h,
    DocCrop? crop,
  ) {
    if (w != null && h != null && w > 0 && h > 0) {
      return DocImage(bytes, w, h, crop: crop);
    }
    final image = decoded ?? _decodeSize(bytes);
    if (image == null) return null;
    // No size given: 96 dpi, as Word assumes.
    final across = crop == null ? 1 : 1 - crop.left - crop.right;
    final down = crop == null ? 1 : 1 - crop.top - crop.bottom;
    return DocImage(
      bytes,
      image.width * 0.75 * across,
      image.height * 0.75 * down,
      crop: crop,
    );
  }

  static img.Image? _decodeSize(Uint8List bytes) {
    try {
      return img.decodeImage(bytes);
    } on Object {
      return null;
    }
  }

  /// The [name] children of [e], also those inside content controls and
  /// custom XML.
  Iterable<XmlElement> _wrapped(XmlElement e, String name) sync* {
    for (final c in e.childElements) {
      if (c.localName == name) {
        yield c;
      } else if (const {
        'sdt',
        'sdtContent',
        'customXml',
      }.contains(c.localName)) {
        yield* _wrapped(c, name);
      }
    }
  }

  DocTable table(XmlElement tbl) {
    final tblPr = xChild(tbl, 'tblPr');
    final grid = [
      for (final c in xChildren(xChild(tbl, 'tblGrid') ?? tbl, 'gridCol'))
        (twips(xAttr(c, 'w')) ?? 0).clamp(1.0, 2000.0),
    ];
    final rows = <List<DocCell>>[];
    for (final tr in _wrapped(tbl, 'tr')) {
      final cells = <DocCell>[];
      for (final tc in _wrapped(tr, 'tc')) {
        final tcPr = xChild(tc, 'tcPr');
        final span = int.tryParse(xVal(xChild(tcPr, 'gridSpan')) ?? '') ?? 1;
        final merge = xChild(tcPr, 'vMerge');
        // A cell merged into the one above prints empty.
        final continued = merge != null && xVal(merge) != 'restart';
        cells.add(
          DocCell(continued ? const [] : blocks(tc), span: span.clamp(1, 63)),
        );
      }
      if (cells.isNotEmpty) rows.add(cells);
    }
    final widest = rows.fold(
      0,
      (n, r) => _max(n, r.fold(0, (s, c) => s + c.span)),
    );
    final mean = grid.isEmpty
        ? 1.0
        : grid.reduce((a, b) => a + b) / grid.length;
    while (grid.length < widest) {
      grid.add(mean);
    }
    final borders =
        tableBordersOf(tblPr) ??
        styles.borders(xVal(xChild(tblPr, 'tblStyle')) ?? styles.defaultTable);
    return DocTable(grid, rows, borders: borders);
  }
}

int _max(int a, int b) => a > b ? a : b;
