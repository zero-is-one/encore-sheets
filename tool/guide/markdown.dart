// The small Markdown subset the user guide is written in. Kept in-house so
// the build needs no packages. website/guide/src/README.md lists what it
// supports; anything else fails the build instead of rendering oddly.
import 'dart:io';

class Section {
  Section(this.title, this.html);

  /// The section's heading, as HTML.
  final String title;
  final String html;
}

/// Renders one section file: a `## Heading` line, then blocks separated by
/// blank lines. [root] is the path from the page to the site root, put in
/// front of relative links.
Section renderSection(
  String markdown, {
  required String id,
  required String root,
  required String source,
  required String? Function(String path) figure,
}) {
  final blocks = markdown.trim().split(RegExp(r'\n\s*\n'));
  final heading = blocks.first.trim();
  if (!heading.startsWith('## ') || heading.contains('\n')) {
    _fail(source, 'must start with a "## Heading" line on its own');
  }
  final title = _inline(heading.substring(3).trim(), root);

  final out = StringBuffer('      <h2 id="$id">$title</h2>\n');
  for (final block in blocks.skip(1)) {
    final lines = block.split('\n');
    final first = lines.first;
    if (first.startsWith('### ')) {
      if (lines.length > 1) _fail(source, 'put a blank line after "$first"');
      out.writeln('      <h3>${_inline(first.substring(4).trim(), root)}</h3>');
    } else if (first.startsWith('## ') || first.startsWith('# ')) {
      _fail(source, 'one "## Heading" per file; use "###" inside it');
    } else if (first.startsWith('![')) {
      out.write(_figure(block, root, source, figure));
    } else if (first.startsWith('- ')) {
      out.write(_list(lines, 'ul', RegExp(r'^- '), root, source));
    } else if (RegExp(r'^\d+\. ').hasMatch(first)) {
      out.write(_list(lines, 'ol', RegExp(r'^\d+\. '), root, source));
    } else {
      final text = lines.map((l) => l.trim()).join(' ');
      out.writeln('      <p>${_inline(text, root)}</p>');
    }
  }
  out.writeln();
  return Section(title, out.toString());
}

/// `![Caption](figures/name.html)` on its own: the mockup in that file, with
/// the caption under it. Hidden from screen readers, as the text around it
/// says the same.
String _figure(
  String block,
  String root,
  String source,
  String? Function(String path) read,
) {
  final m = RegExp(r'^!\[([^\]]+)\]\((figures/[\w-]+\.html)\)$')
      .firstMatch(block.trim());
  if (m == null) {
    _fail(source, 'a mockup is ![Caption](figures/name.html) on its own: '
        '"$block"');
  }
  final art = read(m[2]!) ?? _fail(source, 'no such file: ${m[2]}');
  return '      <figure class="fig">\n'
      '<div class="fig-art" aria-hidden="true">\n${art.trim()}\n</div>\n'
      '<figcaption>${_inline(m[1]!, root)}</figcaption>\n'
      '      </figure>\n';
}

String _list(
  List<String> lines,
  String tag,
  RegExp marker,
  String root,
  String source,
) {
  final items = <String>[];
  for (final line in lines) {
    if (marker.hasMatch(line)) {
      items.add(line.replaceFirst(marker, '').trim());
    } else if (line.startsWith(' ')) {
      items.last += ' ${line.trim()}';
    } else {
      _fail(source, 'list lines must start with the marker or be indented: '
          '"$line"');
    }
  }
  final out = StringBuffer('      <$tag>\n');
  for (final item in items) {
    out.writeln('        <li>${_inline(item, root)}</li>');
  }
  out.writeln('      </$tag>');
  return out.toString();
}

/// `code`, **bold**, *emphasis* and [links](url), after escaping HTML.
String _inline(String text, String root) {
  var html = text
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');
  html = html.replaceAllMapped(
    RegExp(r'`([^`]+)`'),
    (m) => '<code>${m[1]}</code>',
  );
  html = html.replaceAllMapped(
    RegExp(r'\*\*(.+?)\*\*'),
    (m) => '<strong>${m[1]}</strong>',
  );
  html = html.replaceAllMapped(
    RegExp(r'(?<![\w*])\*(?!\s)(.+?)(?<!\s)\*(?![\w*])'),
    (m) => '<em>${m[1]}</em>',
  );
  html = html.replaceAllMapped(
    RegExp(r'\[([^\]]+)\]\(([^)\s]+)\)'),
    (m) => '<a href="${_href(m[2]!, root)}">${m[1]}</a>',
  );
  return html;
}

/// Links are written relative to the site root (`privacy.html#ai`), or as
/// `#id` for another section of the guide.
String _href(String url, String root) {
  if (RegExp(r'^([a-z]+:|#|/)').hasMatch(url)) return url;
  return '$root$url';
}

Never _fail(String source, String message) {
  stderr.writeln('$source: $message');
  exit(1);
}
