/// A work found by an IMSLP search: its wiki page title, split into the
/// work's name and its composer ("Nocturnes, Op.9 (Chopin, Frédéric)" →
/// "Nocturnes, Op.9" and "Chopin, Frédéric").
class ImslpHit {
  const ImslpHit(this.page);

  /// The IMSLP page title, which opens the work.
  final String page;

  String get title => splitImslpTitle(page).title;

  /// "Last, First" as IMSLP writes it ('' : none in the title).
  String get composer => splitImslpTitle(page).composer;

  @override
  bool operator ==(Object other) => other is ImslpHit && other.page == page;

  @override
  int get hashCode => page.hashCode;
}

/// Splits an IMSLP page title at its last bracketed part, the composer.
({String title, String composer}) splitImslpTitle(String page) {
  final m = RegExp(r'^(.*\S)\s*\(([^()]+)\)\s*$').firstMatch(page);
  if (m == null) return (title: page.trim(), composer: '');
  return (title: m.group(1)!, composer: m.group(2)!);
}

/// "Chopin, Frédéric" → "Frédéric Chopin"; anything else unchanged.
String imslpPersonName(String name) {
  final parts = name.split(', ');
  if (parts.length != 2 || parts[1].isEmpty) return name;
  return '${parts[1]} ${parts[0]}';
}

/// Which tab of a work page a file is on.
enum ImslpFileKind { score, parts, arrangement }

/// How a file may be used, from its copyright line.
enum ImslpLicense {
  publicDomain,
  creativeCommons,

  /// Anything else IMSLP lists (rare).
  other,
}

/// One downloadable PDF on a work page.
class ImslpFile {
  const ImslpFile({
    required this.index,
    required this.kind,
    required this.name,
    this.section = '',
    this.editor = '',
    this.arranger = '',
    this.publisher = '',
    this.pages,
    this.size = '',
    this.license = ImslpLicense.publicDomain,
    this.copyright = '',
    this.mirror = '',
    this.downloads,
    this.thumbnail,
  });

  /// IMSLP's file number (#86550), which downloads it.
  final int index;
  final ImslpFileKind kind;

  /// What the file holds: "Complete Score", "Violin Part".
  final String name;

  /// The headings it sits under on the page ("Complete", "For Guitar
  /// (Tárrega)"), joined with " · " ('' : none).
  final String section;
  final String editor;
  final String arranger;

  /// "Leipzig: Fr. Kistner, n.d. [1833]. Plate 995."
  final String publisher;
  final int? pages;

  /// As IMSLP prints it: "1.87MB".
  final String size;
  final ImslpLicense license;

  /// The copyright line as written ("Public Domain", "Creative Commons
  /// Attribution 4.0").
  final String copyright;

  /// "EU" or "CA" when the file is kept on IMSLP's European or Canadian
  /// server: it is still under copyright in some countries ('' : none).
  final String mirror;
  final int? downloads;

  /// The first page's picture.
  final Uri? thumbnail;

  /// Who made this edition: the arranger, else the editor.
  String get credit => arranger.isNotEmpty ? arranger : editor;

  /// Not free everywhere: kept on a mirror outside the US.
  bool get restricted => mirror.isNotEmpty;
}

/// A work page: what the work is, and its PDFs.
class ImslpWork {
  const ImslpWork({
    required this.page,
    this.title = '',
    this.composer = '',
    this.catalogue = '',
    this.key = '',
    this.year = '',
    this.style = '',
    this.instrumentation = '',
    this.files = const [],
    this.seeAlso = const [],
  });

  final String page;

  /// The work title ("Nocturnes"); see [fullTitle].
  final String title;

  /// "Last, First".
  final String composer;

  /// "Op.9", "BWV 1007".
  final String catalogue;

  /// The work's key as IMSLP writes it ("B-flat minor"; '' : none given).
  final String key;
  final String year;

  /// "Romantic", "Baroque".
  final String style;

  /// "piano", "voice, piano".
  final String instrumentation;
  final List<ImslpFile> files;

  /// For a page that only points at other works (a disambiguation page):
  /// the works it lists.
  final List<ImslpHit> seeAlso;

  /// The title a score gets: the page's work part ("Nocturnes, Op.9").
  String get fullTitle {
    final fromPage = splitImslpTitle(page).title;
    if (fromPage.isNotEmpty) return fromPage;
    return catalogue.isEmpty ? title : '$title, $catalogue';
  }

  List<ImslpFile> filesOf(ImslpFileKind kind) => [
    for (final f in files)
      if (f.kind == kind) f,
  ];
}

/// The work [key] as the app writes keys: "B-flat minor" → note "B♭",
/// minor. Null when it isn't one key.
({String note, bool minor})? imslpKey(String key) {
  final m = RegExp(
    r'^([A-G])(?:[- ]?(flat|sharp))?\s+(major|minor)$',
    caseSensitive: false,
  ).firstMatch(key.trim());
  if (m == null) return null;
  final accidental = switch (m.group(2)?.toLowerCase()) {
    'flat' => '♭',
    'sharp' => '♯',
    _ => '',
  };
  return (
    note: m.group(1)!.toUpperCase() + accidental,
    minor: m.group(3)!.toLowerCase() == 'minor',
  );
}
