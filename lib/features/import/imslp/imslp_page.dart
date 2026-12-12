import 'imslp_models.dart';

/// Reads an IMSLP work page (the HTML that the wiki's parse API returns
/// for [page]): its General Information table and the PDFs on its
/// Scores, Parts and Arrangements tabs. A page with neither (one that
/// points at several works) lists those works in [ImslpWork.seeAlso].
ImslpWork parseImslpWork(String page, String html) {
  final infoAt = html.indexOf('id="General_Information"');
  final info = infoAt < 0 ? const <String, String>{} : _info(html, infoAt);
  final files = _files(infoAt < 0 ? html : html.substring(0, infoAt));
  return ImslpWork(
    page: page,
    title: info['Work Title'] ?? '',
    composer: info['Composer'] ?? '',
    catalogue: info['Opus/Catalogue Number'] ?? '',
    key: info['Key'] ?? _movementKey(info['Movements/Sections'] ?? ''),
    year: info['Year/Date of Composition'] ?? '',
    style: info['Piece Style'] ?? '',
    instrumentation: info['Instrumentation'] ?? '',
    files: files,
    seeAlso: files.isEmpty && info.isEmpty ? _links(html, page) : const [],
  );
}

final _row = RegExp(
  r'<tr>\s*<th[^>]*>([\s\S]*?)</th>\s*<td[^>]*>([\s\S]*?)</td>\s*</tr>',
);

/// The General Information table, label → text. Labels drop their short
/// form ("Opus/Catalogue Number", not "Op./Cat. No.").
Map<String, String> _info(String html, int from) {
  final end = html.indexOf('id="Navigation_etc."', from);
  final table = html.substring(from, end < 0 ? html.length : end);
  return {
    for (final m in _row.allMatches(table))
      imslpText(m.group(1)!.replaceAll(_shortLabel, '')): imslpText(
        m.group(2)!,
      ),
  };
}

final _shortLabel = RegExp(r'<span class="ms555">[\s\S]*?</span>');

final _keyInBrackets = RegExp(
  r'\(([A-G](?:-(?:flat|sharp))? (?:major|minor))\)',
);

/// The key of every movement when they share one ("" when they differ).
String _movementKey(String movements) {
  final keys = {
    for (final m in _keyInBrackets.allMatches(movements)) m.group(1)!,
  };
  return keys.length == 1 ? keys.single : '';
}

/// Tab ids on the Sheet Music part of a page, and what their files are.
const _tabs = {
  'tabScore1': ImslpFileKind.score,
  'tabScore3': ImslpFileKind.parts,
  'tabArrTrans': ImslpFileKind.arrangement,
};

final _token = RegExp(
  r'<div class="jq-ui-tabs[^"]*" id="(\w+)"|<h([3-6])>([\s\S]*?)</h\2>|<div class="we">',
);

List<ImslpFile> _files(String html) {
  final start = html.indexOf('id="wpscoresection"');
  if (start < 0) return const [];
  final files = <ImslpFile>[];
  ImslpFileKind? kind;
  final headings = <int, String>{};
  final tokens = _token.allMatches(html, start).toList();
  for (final (i, t) in tokens.indexed) {
    final tab = t.group(1);
    final level = t.group(2);
    if (tab != null) {
      kind = _tabs[tab];
      headings.clear();
    } else if (level != null) {
      final n = int.parse(level);
      headings.removeWhere((k, _) => k >= n);
      // h3 only repeats the tab's own name.
      if (n > 3) headings[n] = imslpText(t.group(3)!);
    } else if (kind != null) {
      final end = i + 1 < tokens.length ? tokens[i + 1].start : html.length;
      final section = [
        for (final n in [4, 5, 6])
          if (headings[n] case final h? when h.isNotEmpty) h,
      ].join(' · ');
      files.addAll(_block(html.substring(t.end, end), kind, section));
    }
  }
  return files;
}

final _fileStart = RegExp(r'<div id="IMSLP(\d+)"');
final _name = RegExp(r'ImagefromIndex/\d+"[^>]*>([\s\S]*?)</a>');
final _mirror = RegExp(r'<b>\s*\((EU|CA)\)\s*</b>');
final _sizePages = RegExp(
  r'>#\d+</a>\s*-\s*([\d.,]+\s*[KMG]B)(?:,\s*(\d+)\s*pp\.)?',
);
final _downloads = RegExp(r'Total number of downloads: (\d+)');
final _stored = RegExp(r'href="/images/[^"]+\.(\w+)"');
final _thumb = RegExp(r'<div class="we_thumb">[\s\S]*?<img[^>]*src="([^"]+)"');

/// The PDFs of one edition: the files listed first, then the table that
/// describes them all.
List<ImslpFile> _block(String html, ImslpFileKind kind, String section) {
  final table = {
    for (final m in _row.allMatches(html))
      imslpText(m.group(1)!.replaceAll(_shortLabel, '')): m.group(2)!,
  };
  String field(String prefix) {
    for (final e in table.entries) {
      if (e.key.startsWith(prefix)) return imslpText(e.value);
    }
    return '';
  }

  // The copyright line ends in editors' "[tag/del]" links.
  final copyright = field('Copyright').split('[').first.trim();
  final license = copyright.startsWith('Public Domain')
      ? ImslpLicense.publicDomain
      : copyright.startsWith('Creative Commons')
      ? ImslpLicense.creativeCommons
      : ImslpLicense.other;
  final thumb = _thumb.firstMatch(html)?.group(1);
  final starts = _fileStart.allMatches(html).toList();
  return [
    for (final (i, s) in starts.indexed)
      ?_file(
        html.substring(
          s.start,
          i + 1 < starts.length ? starts[i + 1].start : html.length,
        ),
        index: int.parse(s.group(1)!),
        kind: kind,
        section: section,
        editor: field('Editor'),
        arranger: field('Arranger'),
        publisher: field('Pub'),
        copyright: copyright,
        license: license,
        thumbnail: i == 0 && thumb != null
            ? Uri.parse('https://imslp.org').resolve(_decode(thumb))
            : null,
      ),
  ];
}

/// One file of an edition; null unless it's a PDF.
ImslpFile? _file(
  String html, {
  required int index,
  required ImslpFileKind kind,
  required String section,
  required String editor,
  required String arranger,
  required String publisher,
  required String copyright,
  required ImslpLicense license,
  Uri? thumbnail,
}) {
  final stored = _stored.firstMatch(html)?.group(1)?.toLowerCase();
  if (stored != 'pdf') return null;
  final sizePages = _sizePages.firstMatch(html);
  final pages = sizePages?.group(2);
  final downloads = _downloads.firstMatch(html)?.group(1);
  return ImslpFile(
    index: index,
    kind: kind,
    name: imslpText(_name.firstMatch(html)?.group(1) ?? ''),
    section: section,
    editor: editor,
    arranger: arranger,
    publisher: publisher,
    pages: pages == null ? null : int.parse(pages),
    size: sizePages?.group(1)?.replaceAll(' ', '') ?? '',
    license: license,
    copyright: copyright,
    mirror: _mirror.firstMatch(html)?.group(1) ?? '',
    downloads: downloads == null ? null : int.parse(downloads),
    thumbnail: thumbnail,
  );
}

final _workLink = RegExp(r'<a href="/wiki/[^"#]+" title="([^"]+)"');

/// The works a pointer page links to ("Clair de lune (Debussy, Claude)"
/// lists three).
List<ImslpHit> _links(String html, String page) => {
  for (final m in _workLink.allMatches(html))
    if (_decode(m.group(1)!) case final t
        when !t.contains(':') &&
            t != page &&
            splitImslpTitle(t).composer.isNotEmpty)
      ImslpHit(t),
}.take(30).toList();

final _break = RegExp(r'<br\s*/?>|</(?:dd|dt|p|li|div|tr|td|th)>');
final _tag = RegExp(r'<[^>]*>');
final _space = RegExp(r'\s+');

/// [html]'s text: line breaks as spaces, other tags dropped, entities
/// decoded, spaces collapsed.
String imslpText(String html) =>
    _decode(html.replaceAll(_break, ' ').replaceAll(_tag, ''))
        .replaceAll(_space, ' ')
        .trim();

final _entity = RegExp(r'&(#x[0-9a-fA-F]+|#\d+|amp|lt|gt|quot|apos|nbsp);');

String _decode(String s) => s.replaceAllMapped(_entity, (m) {
  final e = m.group(1)!;
  if (e.startsWith('#x')) {
    return String.fromCharCode(int.parse(e.substring(2), radix: 16));
  }
  if (e.startsWith('#')) return String.fromCharCode(int.parse(e.substring(1)));
  return switch (e) {
    'amp' => '&',
    'lt' => '<',
    'gt' => '>',
    'quot' => '"',
    'apos' => "'",
    _ => ' ',
  };
});
