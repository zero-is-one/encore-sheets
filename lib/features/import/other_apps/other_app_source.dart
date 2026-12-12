import 'other_app.dart';

/// How a backup's collections come in.
enum CollectionsAs { tags, category, libraries }

/// What the user chose in the review.
class OtherAppChoices {
  const OtherAppChoices({
    required this.parts,
    this.collectionsAs,
    this.skipTitles = const {},
    this.names = const OtherAppNames(),
  });

  final Set<OtherAppPart> parts;

  /// Null: collections are left out.
  final CollectionsAs? collectionsAs;

  /// Same-title scores the user chose to leave out.
  final Set<String> skipTitles;
  final OtherAppNames names;

  bool has(OtherAppPart p) => parts.contains(p);
}

/// Names of the categories an import makes, in the user's language.
class OtherAppNames {
  const OtherAppNames({
    this.artist = 'Artist',
    this.book = 'Book',
    this.year = 'Year',
    this.sourceType = 'Source type',
    this.customGroup = 'Group',
    this.collection = 'Collection',
    this.label = 'Label',
    this.majorKey = '{note} major',
    this.minorKey = '{note} minor',
  });

  final String artist;
  final String book;
  final String year;
  final String sourceType;
  final String customGroup;
  final String collection;
  final String label;

  /// How a key is written, `{note}` standing for its tonic ('F♯').
  final String majorKey;
  final String minorKey;
}

/// Where an import is: song [done] of [total], called [name].
typedef OtherAppProgress = ({int done, int total, String name});

/// Something the import left out or changed, with how many times.
enum OtherAppNote {
  /// Markings on a page the song doesn't have.
  orphanMarks,

  /// Markings on a text, ChordPro, Word or ABC page, laid out anew here.
  reflowedMarks,

  /// Stamps Encore has no match for.
  unknownStamps,

  /// Markings that couldn't be read.
  unreadMarks,

  /// Songs with MIDI messages (not brought in).
  midi,

  /// Songs with notes (Encore has no notes field).
  notes,

  /// Songs with more than one audio track: only the first came in.
  extraAudio,

  /// Song files that couldn't be read or turned into pages.
  unreadFiles,

  /// Password-protected PDFs, left out.
  locked,

  /// Files in the backup that aren't scores (the app's own records,
  /// audio), left out.
  otherFiles,

  /// The backup is damaged: whatever comes after the damage was lost.
  damaged,

  /// Pages with drawings or text Encore can't bring in yet.
  markedPages,
}

class OtherAppResult {
  OtherAppResult();

  var scores = 0;
  var setlists = 0;
  var duplicates = 0;
  var missing = 0;
  var cancelled = false;
  final notes = <OtherAppNote, int>{};

  void note(OtherAppNote n, [int count = 1]) {
    if (count > 0) notes[n] = (notes[n] ?? 0) + count;
  }
}

/// A backup that's been read and can be imported.
abstract class OtherAppSource {
  Future<OtherAppResult> run(
    OtherAppChoices choices, {
    required void Function(OtherAppProgress p) progress,
    required bool Function() cancelled,
  });

  /// Removes temporary files.
  Future<void> dispose();
}
