part of 'library_db.dart';

// Dates are ISO-8601 text, written and parsed exactly as the JSON
// documents did (`toIso8601String` / `DateTime.tryParse`), so a date keeps
// whether it was local or UTC.

/// Scores, the Trash's included ([trashedAt] set).
@DataClassName('ScoreRow')
class Scores extends Table {
  /// This device's own id ([Score.id]).
  IntColumn get id => integer()();
  TextColumn get uid => text()();
  TextColumn get title => text()();
  TextColumn get composer => text().withDefault(const Constant(''))();
  TextColumn get era => text().withDefault(const Constant(''))();
  IntColumn get pages => integer().withDefault(const Constant(1))();
  TextColumn get openedAt => text().nullable()();
  TextColumn get addedAt => text().nullable()();
  BoolColumn get annotated => boolean().withDefault(const Constant(false))();
  IntColumn get rating => integer().withDefault(const Constant(0))();
  IntColumn get difficulty => integer().withDefault(const Constant(0))();
  TextColumn get keySignature => text().withDefault(const Constant(''))();
  IntColumn get seconds => integer().nullable()();
  TextColumn get file => text().nullable()();
  TextColumn get updatedAt => text().nullable()();
  TextColumn get parent => text().withDefault(const Constant(''))();
  IntColumn get fromPage => integer().withDefault(const Constant(0))();
  IntColumn get toPage => integer().withDefault(const Constant(0))();

  /// When each part last changed ([ScoreSection]); null: not dated.
  TextColumn get editedDocument => text().nullable()();
  TextColumn get editedDetails => text().nullable()();
  TextColumn get editedGroups => text().nullable()();
  TextColumn get editedDisplay => text().nullable()();
  TextColumn get editedMidi => text().nullable()();
  TextColumn get editedAnnotations => text().nullable()();
  TextColumn get editedAudio => text().nullable()();

  /// In the Trash since then; null: in the library.
  TextColumn get trashedAt => text().nullable()();

  /// Its place in its list (the library's, most recently opened first, or
  /// the Trash's, newest first): ascending.
  RealColumn get sortKey => real()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Which libraries ([MusicLibraries]) each score is in, in order.
@DataClassName('ScoreLibraryRow')
class ScoreLibraries extends Table {
  IntColumn get scoreId =>
      integer().references(Scores, #id, onDelete: KeyAction.cascade)();
  TextColumn get libraryUid => text()();
  IntColumn get position => integer()();

  @override
  Set<Column> get primaryKey => {scoreId, libraryUid};
}

/// Libraries, in the order they were made.
@DataClassName('MusicLibraryRow')
class MusicLibraries extends Table {
  TextColumn get uid => text()();
  TextColumn get name => text()();
  TextColumn get updatedAt => text().nullable()();
  IntColumn get position => integer()();

  /// Its setlist folders and their order ([SetlistFolders]), as JSON.
  TextColumn get folders => text().withDefault(const Constant('{}'))();

  @override
  Set<Column> get primaryKey => {uid};
}

/// Each library's categories ([ScoreCategory]), and the hidden one that
/// holds tags ([tagsCategory]).
@DataClassName('CategoryRow')
class Categories extends Table {
  TextColumn get uid => text()();

  /// '' for [tagsCategory].
  TextColumn get libraryUid => text()();
  TextColumn get name => text()();
  IntColumn get color => integer().withDefault(const Constant(0))();
  BoolColumn get single => boolean().withDefault(const Constant(false))();
  IntColumn get position => integer()();

  @override
  Set<Column> get primaryKey => {uid};
}

/// The values of every category (and every tag), matched ignoring case
/// and accents: one row per [nameKey] in a category.
@DataClassName('CategoryValueRow')
class CategoryValues extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Permanent id, the same on every synced device.
  TextColumn get uid => text().unique()();
  TextColumn get categoryUid => text()();

  /// As typed ("Piano").
  TextColumn get name => text()();

  /// [name] folded (`foldValue`): "piano".
  TextColumn get nameKey => text()();

  /// Its place in the category's list (Filters, Metadata); null: used by
  /// scores but not listed (every tag).
  IntColumn get position => integer().nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {categoryUid, nameKey},
  ];
}

/// Each score's values (its tags too), in order within each category.
@DataClassName('ScoreValueRow')
class ScoreValues extends Table {
  IntColumn get scoreId =>
      integer().references(Scores, #id, onDelete: KeyAction.cascade)();
  IntColumn get valueId =>
      integer().references(CategoryValues, #id, onDelete: KeyAction.cascade)();
  IntColumn get position => integer()();

  @override
  Set<Column> get primaryKey => {scoreId, valueId};
}

/// Setlists, the Trash's included ([trashedAt] set). Running order in
/// [SetlistEntries].
@DataClassName('SetlistRow')
class Setlists extends Table {
  TextColumn get id => text()();
  TextColumn get uid => text()();
  TextColumn get name => text()();
  TextColumn get meta => text().withDefault(const Constant(''))();
  TextColumn get folder => text().withDefault(const Constant(''))();
  TextColumn get library => text().withDefault(const Constant(''))();
  TextColumn get notes => text().withDefault(const Constant(''))();

  /// The paper of [notes] as a sticky; null: yellow.
  IntColumn get notesColor => integer().nullable()();

  /// Its other notes: a small JSON list.
  TextColumn get stickies => text().withDefault(const Constant('[]'))();
  BoolColumn get perform => boolean().withDefault(const Constant(false))();
  TextColumn get playOrder => text().withDefault(const Constant('manual'))();

  /// Empty slots and slots waiting for a score: small JSON lists.
  TextColumn get placeholders => text().withDefault(const Constant('[]'))();
  TextColumn get waiting => text().withDefault(const Constant('{}'))();
  TextColumn get playedAt => text().nullable()();
  TextColumn get addedAt => text().nullable()();
  TextColumn get updatedAt => text().nullable()();

  /// In the Trash since then; null: in the library.
  TextColumn get trashedAt => text().nullable()();
  RealColumn get sortKey => real()();

  @override
  Set<Column> get primaryKey => {id};
}

/// A setlist's running order. Score ids aren't references: a slot keeps
/// its id while the score is in the Trash.
@DataClassName('SetlistEntryRow')
class SetlistEntries extends Table {
  TextColumn get setlistId =>
      text().references(Setlists, #id, onDelete: KeyAction.cascade)();
  IntColumn get position => integer()();
  IntColumn get scoreId => integer()();

  @override
  Set<Column> get primaryKey => {setlistId, position};
}

/// Erased scores and setlists, deleted libraries: uid → when, so sync can
/// tell a deletion from an item the other device never had.
@DataClassName('TombstoneRow')
class Tombstones extends Table {
  /// 'scores', 'setlists' or 'libraries'.
  TextColumn get kind => text()();
  TextColumn get uid => text()();
  TextColumn get at => text()();

  @override
  Set<Column> get primaryKey => {kind, uid};
}

/// The library's other state, kept on this device: the current library,
/// recents, the setlist being played. Values are JSON.
@DataClassName('LibraryStateRow')
class LibraryState extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
