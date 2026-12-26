import '../../core/l10n/l10n.dart';
import '../../core/storage/app_storage.dart';

/// How a score's title is made from its file name.
enum TitleRule {
  /// Tidied: underscores read as spaces, "Title - Composer" split, each
  /// word capitalised ("clair_de_lune - debussy.pdf" → "Clair De Lune",
  /// "Debussy").
  smart,

  /// The file name without its extension, untouched.
  exact;

  String label(AppLocalizations l10n) => switch (this) {
    smart => l10n.importOptionsNamingSmart,
    exact => l10n.importOptionsNamingExact,
  };

  /// A line under its name in the menu.
  String hint(AppLocalizations l10n) => switch (this) {
    smart => l10n.importOptionsNamingSmartHint,
    exact => l10n.importOptionsNamingExactHint,
  };
}

/// What to do with a file that's already in the library.
enum DuplicateRule {
  skip,

  /// Add it again as a score of its own (with its own copy).
  addAgain;

  String label(AppLocalizations l10n) => switch (this) {
    skip => l10n.importOptionsDuplicatesSkip,
    addAgain => l10n.importOptionsDuplicatesAgain,
  };

  /// A line under its name in the menu; null when it needs none.
  String? hint(AppLocalizations l10n) => switch (this) {
    skip => null,
    addAgain => l10n.importOptionsDuplicatesAgainHint,
  };
}

/// What happens once a single score is imported.
enum AfterImport {
  /// Open it in the reader.
  open,

  /// Open it in the reader with its details showing, to edit them.
  details,

  /// Leave it in the library and stay where you were.
  stay;

  String label(AppLocalizations l10n) => switch (this) {
    open => l10n.importOptionsAfterOpen,
    details => l10n.importOptionsAfterDetails,
    stay => l10n.importOptionsAfterStay,
  };
}

/// Groups the new scores join: setlists (by id), setlists to make for
/// them ([newSetlists], by name), libraries (by uid), and values for the
/// score fields that group scores.
class ImportGroups {
  const ImportGroups({
    this.setlists = const [],
    this.newSetlists = const [],
    this.libraries = const [],
    this.composers = const [],
    this.genres = const [],
    this.tags = const [],
    this.key = '',
  });

  final List<String> setlists;
  final List<String> newSetlists;
  final List<String> libraries;
  final List<String> composers;
  final List<String> genres;
  final List<String> tags;
  final String key;

  /// How many groups are picked (counted on the Add to tab).
  int get count =>
      setlists.length +
      newSetlists.length +
      libraries.length +
      composers.length +
      genres.length +
      tags.length +
      (key.isEmpty ? 0 : 1);

  ImportGroups copyWith({
    List<String>? setlists,
    List<String>? newSetlists,
    List<String>? libraries,
    List<String>? composers,
    List<String>? genres,
    List<String>? tags,
    String? key,
  }) => ImportGroups(
    setlists: setlists ?? this.setlists,
    newSetlists: newSetlists ?? this.newSetlists,
    libraries: libraries ?? this.libraries,
    composers: composers ?? this.composers,
    genres: genres ?? this.genres,
    tags: tags ?? this.tags,
    key: key ?? this.key,
  );
}

/// The choices in the Import Settings dialog. The naming, PDF title,
/// page and duplicate options and [after] are remembered for next time
/// (`import-options.json`); the title and [groups] fit one import only.
class ImportOptions {
  const ImportOptions({
    this.title = '',
    this.naming = TitleRule.smart,
    this.pdfTitle = false,
    this.readNames = true,
    this.joinImages = true,
    this.autoCrop = false,
    this.outlineBookmarks = true,
    this.duplicates = DuplicateRule.skip,
    this.groups = const ImportGroups(),
    this.after = AfterImport.open,
  });

  factory ImportOptions.fromJson(Map<String, Object?> j) => ImportOptions(
    naming: TitleRule.values.asNameMap()[j['naming']] ?? TitleRule.smart,
    pdfTitle: j['pdfTitle'] as bool? ?? false,
    readNames: j['readNames'] as bool? ?? true,
    joinImages: j['joinImages'] as bool? ?? true,
    autoCrop: j['autoCrop'] as bool? ?? false,
    outlineBookmarks: j['outlineBookmarks'] as bool? ?? true,
    duplicates:
        DuplicateRule.values.asNameMap()[j['duplicates']] ?? DuplicateRule.skip,
    after: AfterImport.values.asNameMap()[j['after']] ?? AfterImport.open,
  );

  /// The options last used (defaults the first time).
  static ImportOptions get saved =>
      ImportOptions.fromJson(AppStorage.read(_doc) ?? const {});

  static const _doc = 'import-options';

  /// Remembers these options (not the title or groups) for next time.
  void save() => AppStorage.write(_doc, toJson());

  /// Typed title for the one score being imported ('' : from the file).
  final String title;
  final TitleRule naming;

  /// Use the title saved inside a PDF, when it has one.
  final bool pdfTitle;

  /// Read the title and composer off the first page of a file whose name
  /// says nothing ("scan_0042").
  final bool readNames;

  /// Join numbered images ("song_1.jpg", "song_2.jpg") into one score.
  final bool joinImages;

  /// Crop each page to its printed area.
  final bool autoCrop;

  /// Turn a PDF's table of contents into bookmarks.
  final bool outlineBookmarks;
  final DuplicateRule duplicates;
  final ImportGroups groups;

  /// What happens after importing one score (several never open).
  final AfterImport after;

  ImportOptions copyWith({
    String? title,
    TitleRule? naming,
    bool? pdfTitle,
    bool? readNames,
    bool? joinImages,
    bool? autoCrop,
    bool? outlineBookmarks,
    DuplicateRule? duplicates,
    ImportGroups? groups,
    AfterImport? after,
  }) => ImportOptions(
    title: title ?? this.title,
    naming: naming ?? this.naming,
    pdfTitle: pdfTitle ?? this.pdfTitle,
    readNames: readNames ?? this.readNames,
    joinImages: joinImages ?? this.joinImages,
    autoCrop: autoCrop ?? this.autoCrop,
    outlineBookmarks: outlineBookmarks ?? this.outlineBookmarks,
    duplicates: duplicates ?? this.duplicates,
    groups: groups ?? this.groups,
    after: after ?? this.after,
  );

  Map<String, Object?> toJson() => {
    'naming': naming.name,
    'pdfTitle': pdfTitle,
    'readNames': readNames,
    'joinImages': joinImages,
    'autoCrop': autoCrop,
    'outlineBookmarks': outlineBookmarks,
    'duplicates': duplicates.name,
    'after': after.name,
  };
}
