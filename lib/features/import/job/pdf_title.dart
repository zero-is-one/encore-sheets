import 'dart:convert';
import 'dart:typed_data';

/// The title saved inside a PDF, or null if it has none (or keeps it where
/// this can't read it, such as a compressed object stream). Reads the
/// document information dictionary the trailer names (`/Info n g R`), then
/// falls back to the XMP metadata's `dc:title`.
String? pdfTitle(Uint8List bytes) {
  final text = latin1.decode(bytes, allowInvalid: true);
  // A protected PDF's strings are scrambled; its metadata may not be.
  final info = _encrypted.hasMatch(text) ? null : _infoTitle(text);
  return info ?? _xmpTitle(bytes, text);
}

/// The trailer's entry for a protected PDF.
final _encrypted = RegExp(r'/Encrypt(?:\s+\d+\s+\d+\s+R|\s*<<)');

String? _infoTitle(String text) {
  final refs = RegExp(r'/Info\s+(\d+)\s+(\d+)\s+R').allMatches(text).toList();
  // The last trailer is the newest (incremental updates add trailers).
  for (final ref in refs.reversed) {
    final obj = RegExp('(?:^|[^0-9])${ref.group(1)}\\s+${ref.group(2)}\\s+obj')
        .allMatches(text)
        .lastOrNull;
    if (obj == null) continue;
    final end = text.indexOf('endobj', obj.end);
    final dict = text.substring(obj.end, end < 0 ? text.length : end);
    final at = RegExp(r'/Title\s*').firstMatch(dict);
    if (at == null) continue;
    final title = _string(dict, at.end);
    if (title != null && title.trim().isNotEmpty) return _tidy(title);
  }
  return null;
}

String? _xmpTitle(Uint8List bytes, String text) {
  final at = text.indexOf('<dc:title');
  if (at < 0) return null;
  final end = text.indexOf('</dc:title>', at);
  if (end < 0) return null;
  // XMP is UTF-8: decode those bytes as such.
  final xml = utf8.decode(bytes.sublist(at, end), allowMalformed: true);
  final li = RegExp(r'<rdf:li[^>]*>([^<]*)</rdf:li>').firstMatch(xml);
  final title = li?.group(1)?.trim() ?? '';
  return title.isEmpty ? null : _tidy(_unescapeXml(title));
}

/// The PDF string at [i] in [s]: a literal `( … )` or hex `< … >`.
String? _string(String s, int i) {
  if (i >= s.length) return null;
  if (s[i] == '(') return _decode(_literal(s, i + 1));
  if (s[i] == '<' && (i + 1 >= s.length || s[i + 1] != '<')) {
    final end = s.indexOf('>', i);
    if (end < 0) return null;
    var hex = s.substring(i + 1, end).replaceAll(RegExp(r'\s'), '');
    if (hex.length.isOdd) hex = '${hex}0';
    return _decode([
      for (var k = 0; k < hex.length; k += 2)
        int.tryParse(hex.substring(k, k + 2), radix: 16) ?? 0,
    ]);
  }
  return null;
}

/// The bytes of a literal string starting after its `(`: balanced
/// parentheses and backslash escapes.
List<int> _literal(String s, int i) {
  final out = <int>[];
  var depth = 0;
  while (i < s.length) {
    final c = s[i];
    if (c == '\\' && i + 1 < s.length) {
      final n = s[i + 1];
      const simple = {'n': 10, 'r': 13, 't': 9, 'b': 8, 'f': 12};
      if (simple[n] case final v?) {
        out.add(v);
        i += 2;
      } else if (RegExp('[0-7]').hasMatch(n)) {
        var j = i + 1;
        while (j < s.length && j < i + 4 && RegExp('[0-7]').hasMatch(s[j])) {
          j++;
        }
        out.add(int.parse(s.substring(i + 1, j), radix: 8) & 0xFF);
        i = j;
      } else if (n == '\r' || n == '\n') {
        i += 2;
        if (n == '\r' && i < s.length && s[i] == '\n') i++;
      } else {
        out.add(n.codeUnitAt(0));
        i += 2;
      }
      continue;
    }
    if (c == '(') depth++;
    if (c == ')') {
      if (depth == 0) break;
      depth--;
    }
    out.add(c.codeUnitAt(0));
    i++;
  }
  return out;
}

/// Text from string bytes: UTF-16 with a byte order mark, UTF-8 with one,
/// otherwise PDFDocEncoding (read as Latin-1, which matches it for
/// letters).
String _decode(List<int> b) {
  if (b.length >= 2 && b[0] == 0xFE && b[1] == 0xFF) {
    return String.fromCharCodes([
      for (var i = 2; i + 1 < b.length; i += 2) (b[i] << 8) | b[i + 1],
    ]);
  }
  if (b.length >= 2 && b[0] == 0xFF && b[1] == 0xFE) {
    return String.fromCharCodes([
      for (var i = 2; i + 1 < b.length; i += 2) b[i] | (b[i + 1] << 8),
    ]);
  }
  if (b.length >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF) {
    return utf8.decode(b.sublist(3), allowMalformed: true);
  }
  return String.fromCharCodes(b);
}

String _unescapeXml(String s) => s
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'")
    .replaceAll('&amp;', '&');

String _tidy(String s) => s
    .replaceAll(RegExp(r'[\x00-\x1F]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();
