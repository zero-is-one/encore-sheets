import 'package:xml/xml.dart';

import 'docx_model.dart';

/// [e]'s first child element named [local], whatever its prefix.
XmlElement? xChild(XmlElement? e, String local) {
  if (e == null) return null;
  for (final c in e.childElements) {
    if (c.name.local == local) return c;
  }
  return null;
}

/// [e]'s child elements named [local].
Iterable<XmlElement> xChildren(XmlElement e, String local) =>
    e.childElements.where((c) => c.name.local == local);

/// [e]'s first descendant element named [local].
XmlElement? xFind(XmlElement e, String local) {
  for (final d in e.descendantElements) {
    if (d.name.local == local) return d;
  }
  return null;
}

/// [e]'s attribute named [local], whatever its prefix.
String? xAttr(XmlElement? e, String local) {
  if (e == null) return null;
  for (final a in e.attributes) {
    if (a.name.local == local) return a.value;
  }
  return null;
}

/// [e]'s `w:val`.
String? xVal(XmlElement? e) => xAttr(e, 'val');

double? _number(String? v) => v == null ? null : double.tryParse(v);

/// Twentieths of a point (Word's "twips") to points.
double? twips(String? v) => switch (_number(v)) {
  final n? => n / 20,
  null => null,
};

/// An on/off property: present means on unless its value says off.
bool? _flag(XmlElement? rPr, String local) {
  final e = xChild(rPr, local);
  if (e == null) return null;
  return switch (xVal(e)) {
    '0' || 'false' || 'off' || 'none' => false,
    _ => true,
  };
}

/// Run properties as written: unset ones (null) come from the layer below.
class RunProps {
  const RunProps({
    this.size,
    this.bold,
    this.italic,
    this.underline,
    this.strike,
    this.caps,
    this.hidden,
    this.color,
    this.highlight,
    this.face,
    this.vertical,
  });

  /// Reads a `w:rPr`.
  factory RunProps.read(XmlElement? rPr) {
    if (rPr == null) return const RunProps();
    final u = xChild(rPr, 'u');
    final color = xVal(xChild(rPr, 'color'));
    final shading = xAttr(xChild(rPr, 'shd'), 'fill');
    return RunProps(
      size: switch (_number(xVal(xChild(rPr, 'sz')))) {
        final half? => half / 2,
        null => null,
      },
      bold: _flag(rPr, 'b'),
      italic: _flag(rPr, 'i'),
      underline: u == null ? null : xVal(u) != 'none',
      strike: _flag(rPr, 'strike') ?? _flag(rPr, 'dstrike'),
      caps: _flag(rPr, 'caps'),
      hidden: _flag(rPr, 'vanish'),
      color: _hex(color),
      highlight: _highlights[xVal(xChild(rPr, 'highlight'))] ?? _hex(shading),
      face: _face(xChild(rPr, 'rFonts')),
      vertical: switch (xVal(xChild(rPr, 'vertAlign'))) {
        'superscript' => DocVertical.superscript,
        'subscript' => DocVertical.subscript,
        'baseline' => DocVertical.baseline,
        _ => null,
      },
    );
  }

  final double? size;
  final bool? bold;
  final bool? italic;
  final bool? underline;
  final bool? strike;
  final bool? caps;
  final bool? hidden;
  final int? color;
  final int? highlight;
  final DocFace? face;
  final DocVertical? vertical;

  /// [top] laid over this.
  RunProps over(RunProps top) => RunProps(
    size: top.size ?? size,
    bold: top.bold ?? bold,
    italic: top.italic ?? italic,
    underline: top.underline ?? underline,
    strike: top.strike ?? strike,
    caps: top.caps ?? caps,
    hidden: top.hidden ?? hidden,
    color: top.color ?? color,
    highlight: top.highlight ?? highlight,
    face: top.face ?? face,
    vertical: top.vertical ?? vertical,
  );

  DocRunStyle get style => DocRunStyle(
    size: size ?? 11,
    bold: bold ?? false,
    italic: italic ?? false,
    underline: underline ?? false,
    strike: strike ?? false,
    caps: caps ?? false,
    color: color,
    highlight: highlight,
    face: face ?? DocFace.sans,
    vertical: vertical ?? DocVertical.baseline,
  );
}

int? _hex(String? v) {
  if (v == null || v == 'auto' || v.length != 6) return null;
  return int.tryParse(v, radix: 16);
}

const _highlights = {
  'yellow': 0xFFFF00,
  'green': 0x00FF00,
  'cyan': 0x00FFFF,
  'magenta': 0xFF00FF,
  'blue': 0x0000FF,
  'red': 0xFF0000,
  'darkBlue': 0x000080,
  'darkCyan': 0x008080,
  'darkGreen': 0x008000,
  'darkMagenta': 0x800080,
  'darkRed': 0x800000,
  'darkYellow': 0x808000,
  'darkGray': 0x808080,
  'lightGray': 0xC0C0C0,
  'black': 0x000000,
};

/// The bundled face closest to a run's font (theme fonts: sans).
DocFace? _face(XmlElement? fonts) {
  final name = (xAttr(fonts, 'ascii') ?? xAttr(fonts, 'hAnsi'))?.toLowerCase();
  if (name == null) return null;
  const mono = ['mono', 'courier', 'consolas', 'menlo', 'console', 'code'];
  const serif = [
    'times',
    'georgia',
    'garamond',
    'cambria',
    'antiqua',
    'palatino',
    'baskerville',
    'serif',
    'minion',
    'century',
    'bookman',
    'didot',
    'bodoni',
    'caslon',
    'constantia',
    'lora',
  ];
  if (mono.any(name.contains)) return DocFace.mono;
  if (name.contains('sans')) return DocFace.sans;
  if (serif.any(name.contains)) return DocFace.serif;
  return DocFace.sans;
}

/// Paragraph properties as written: unset ones (null) come from the layer
/// below.
class ParaProps {
  const ParaProps({
    this.align,
    this.indentLeft,
    this.indentRight,
    this.firstLine,
    this.spaceBefore,
    this.spaceAfter,
    this.lineMultiple,
    this.lineExact,
    this.contextual,
    this.pageBreakBefore,
    this.numId,
    this.level,
  });

  /// Reads a `w:pPr`.
  factory ParaProps.read(XmlElement? pPr) {
    if (pPr == null) return const ParaProps();
    final ind = xChild(pPr, 'ind');
    final spacing = xChild(pPr, 'spacing');
    final numPr = xChild(pPr, 'numPr');
    final hanging = twips(xAttr(ind, 'hanging'));
    final line = _number(xAttr(spacing, 'line'));
    final rule = xAttr(spacing, 'lineRule') ?? 'auto';
    return ParaProps(
      align: switch (xVal(xChild(pPr, 'jc'))) {
        'center' => DocAlign.center,
        'right' || 'end' => DocAlign.right,
        'both' || 'distribute' => DocAlign.justify,
        'left' || 'start' => DocAlign.left,
        _ => null,
      },
      indentLeft: twips(xAttr(ind, 'left') ?? xAttr(ind, 'start')),
      indentRight: twips(xAttr(ind, 'right') ?? xAttr(ind, 'end')),
      firstLine: hanging != null ? -hanging : twips(xAttr(ind, 'firstLine')),
      spaceBefore: twips(xAttr(spacing, 'before')),
      spaceAfter: twips(xAttr(spacing, 'after')),
      lineMultiple: line != null && rule == 'auto' ? line / 240 : null,
      lineExact: line != null && rule != 'auto' ? line / 20 : null,
      contextual: _flag(pPr, 'contextualSpacing'),
      pageBreakBefore: _flag(pPr, 'pageBreakBefore'),
      numId: int.tryParse(xVal(xChild(numPr, 'numId')) ?? ''),
      level: int.tryParse(xVal(xChild(numPr, 'ilvl')) ?? ''),
    );
  }

  final DocAlign? align;
  final double? indentLeft;
  final double? indentRight;
  final double? firstLine;
  final double? spaceBefore;
  final double? spaceAfter;

  /// Line spacing as a multiple of single, or exactly in points.
  final double? lineMultiple;
  final double? lineExact;

  /// No space between paragraphs of the same style.
  final bool? contextual;
  final bool? pageBreakBefore;
  final int? numId;
  final int? level;

  /// [top] laid over this. Line spacing set either way replaces both.
  ParaProps over(ParaProps top) {
    final line = top.lineMultiple != null || top.lineExact != null;
    return ParaProps(
      align: top.align ?? align,
      indentLeft: top.indentLeft ?? indentLeft,
      indentRight: top.indentRight ?? indentRight,
      firstLine: top.firstLine ?? firstLine,
      spaceBefore: top.spaceBefore ?? spaceBefore,
      spaceAfter: top.spaceAfter ?? spaceAfter,
      lineMultiple: line ? top.lineMultiple : lineMultiple,
      lineExact: line ? top.lineExact : lineExact,
      contextual: top.contextual ?? contextual,
      pageBreakBefore: top.pageBreakBefore ?? pageBreakBefore,
      numId: top.numId ?? numId,
      level: top.level ?? level,
    );
  }
}

class _Style {
  const _Style(this.name, this.basedOn, this.run, this.para, this.borders);

  final String name;
  final String? basedOn;
  final RunProps run;
  final ParaProps para;

  /// For a table style: whether it rules its cells (null: not said).
  final bool? borders;
}

/// Whether a `w:tblBorders` draws any line (null: none given).
bool? tableBordersOf(XmlElement? tblPr) {
  final borders = xChild(tblPr, 'tblBorders');
  if (borders == null) return null;
  return borders.childElements.any(
    (b) => !const {'none', 'nil'}.contains(xVal(b)),
  );
}

/// `word/styles.xml`: the document defaults and the named styles, each
/// resolved through the styles it's based on.
class DocxStyles {
  DocxStyles.parse(XmlDocument? doc) {
    final root = doc?.rootElement;
    if (root == null) return;
    final defaults = xChild(root, 'docDefaults');
    defaultRun = RunProps.read(xChild(xChild(defaults, 'rPrDefault'), 'rPr'));
    defaultPara = ParaProps.read(xChild(xChild(defaults, 'pPrDefault'), 'pPr'));
    for (final s in xChildren(root, 'style')) {
      final id = xAttr(s, 'styleId');
      if (id == null) continue;
      final type = xAttr(s, 'type');
      _styles[id] = _Style(
        xVal(xChild(s, 'name')) ?? id,
        xVal(xChild(s, 'basedOn')),
        RunProps.read(xChild(s, 'rPr')),
        ParaProps.read(xChild(s, 'pPr')),
        tableBordersOf(xChild(s, 'tblPr')),
      );
      final isDefault = const {'1', 'true', 'on'}.contains(xAttr(s, 'default'));
      if (isDefault && type == 'paragraph') defaultParagraph = id;
      if (isDefault && type == 'table') defaultTable = id;
    }
  }

  RunProps defaultRun = const RunProps();
  ParaProps defaultPara = const ParaProps();
  String? defaultParagraph;
  String? defaultTable;
  final _styles = <String, _Style>{};

  /// [id]'s style and those it's based on, base first.
  List<_Style> _chain(String? id) {
    final out = <_Style>[];
    final seen = <String>{};
    while (id != null && seen.add(id)) {
      final s = _styles[id];
      if (s == null) break;
      out.insert(0, s);
      id = s.basedOn;
    }
    return out;
  }

  /// Style [id]'s run properties (a heading look for a missing heading
  /// style).
  RunProps run(String? id) {
    final chain = _chain(id);
    if (chain.isEmpty && id != null) return _headingFallback(id);
    return chain.fold(const RunProps(), (p, s) => p.over(s.run));
  }

  ParaProps para(String? id) =>
      _chain(id).fold(const ParaProps(), (p, s) => p.over(s.para));

  /// Table style [id] rules its cells.
  bool borders(String? id) {
    for (final s in _chain(id).reversed) {
      if (s.borders case final b?) return b;
    }
    return false;
  }

  /// Style [id]'s name, lower case ('' : no such style).
  String name(String? id) => (_styles[id]?.name ?? '').toLowerCase();

  static RunProps _headingFallback(String id) {
    final lower = id.toLowerCase().replaceAll(' ', '');
    if (lower == 'title') return const RunProps(size: 26, bold: true);
    final m = RegExp(r'^heading(\d)$').firstMatch(lower);
    if (m == null) return const RunProps();
    final level = int.parse(m.group(1)!);
    return RunProps(size: level == 1 ? 16 : (level == 2 ? 13 : 12), bold: true);
  }
}
