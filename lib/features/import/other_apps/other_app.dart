import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import 'other_app_source.dart';

export 'other_app_source.dart';

/// Another sheet music app whose backup file Encore can take a whole
/// library from. Named in plain text only: no logos, no claim of being
/// affiliated with it.
enum OtherApp {
  forScore,
  mobileSheets;

  String label(AppLocalizations l10n) => switch (this) {
    forScore => l10n.importOtherAppForScore,
    mobileSheets => l10n.importOtherAppMobileSheets,
  };

  /// The backup file's extension, without the dot.
  String get extension => switch (this) {
    forScore => '4sb',
    mobileSheets => 'msb',
  };

  /// For an import still being tested: the public GitHub issue where
  /// people can share example backups. A warning linking to it shows
  /// before each import. Null: the import is not experimental.
  Uri? get experimentalIssue => switch (this) {
    forScore => Uri.parse(
      'https://github.com/zero-is-one/encore-sheets/issues/94',
    ),
    mobileSheets => Uri.parse(
      'https://github.com/zero-is-one/encore-sheets/issues/90',
    ),
  };

  /// Tells the two apart in the review dialog's tile.
  Color get tint => switch (this) {
    forScore => const Color(0xFFB69CFF),
    mobileSheets => EncoreColors.sky,
  };
}

/// What can be brought in from another app's backup, each a line of the
/// review dialog the user can leave out.
enum OtherAppPart {
  scores,
  setlists,
  markings,
  bookmarks,
  categories,
  audio;

  String label(AppLocalizations l10n) => switch (this) {
    scores => l10n.importOtherPartScores,
    setlists => l10n.importOtherPartSetlists,
    markings => l10n.importOtherPartMarkings,
    bookmarks => l10n.importOtherPartBookmarks,
    categories => l10n.importOtherPartCategories,
    audio => l10n.importOtherPartAudio,
  };

  /// Chosen when the review opens. Audio is left out: it is large and
  /// often not wanted.
  bool get chosenByDefault => this != audio;
}

/// What a backup file holds, as read before anything is imported.
class OtherAppBackup {
  const OtherAppBackup({
    required this.app,
    required this.name,
    required this.counts,
    this.audioBytes = 0,
    this.duplicates = 0,
    this.missingFiles = 0,
    this.collections = 0,
    this.sameTitles = const [],
    this.onlyFiles = false,
    this.source,
  });

  /// Stand-in figures for an app whose backups can't be read yet.
  factory OtherAppBackup.placeholder(OtherApp app) => OtherAppBackup(
    app: app,
    name: 'Library 2026-11-30',
    counts: const {
      OtherAppPart.scores: 412,
      OtherAppPart.setlists: 38,
      OtherAppPart.markings: 1920,
      OtherAppPart.bookmarks: 264,
      OtherAppPart.categories: 6,
    },
    audioBytes: 2254857830,
    duplicates: 17,
    missingFiles: 3,
  );

  final OtherApp app;

  /// The backup's file name, without its extension.
  final String name;

  /// How many of each part it holds; audio is [audioBytes] instead.
  final Map<OtherAppPart, int> counts;
  final int audioBytes;

  /// Scores already in this library, skipped.
  final int duplicates;

  /// Files the backup names but doesn't contain.
  final int missingFiles;

  /// Collections (or other named groups of scores) the backup has, which
  /// can come in as libraries, a category or tags.
  final int collections;

  /// Titles of scores to import that the library already has a score of
  /// the same name for (a different file), each asked about.
  final List<String> sameTitles;

  /// Only the score files can be read, not what the app kept about them
  /// (titles, setlists, markings): each score is named after its file.
  final bool onlyFiles;

  /// Runs the import (null for stand-in figures).
  final OtherAppSource? source;

  int count(OtherAppPart part) => counts[part] ?? 0;

  /// Scores an import adds.
  int get newScores => count(OtherAppPart.scores) - duplicates;

  /// Parts with something in them.
  List<OtherAppPart> get parts => [
    for (final p in OtherAppPart.values)
      if (p == OtherAppPart.audio ? audioBytes > 0 : count(p) > 0) p,
  ];
}
