/// A MobileSheets library as read from a backup's database: songs with
/// their files and details, setlists and collections. Only what Encore
/// can use is kept.
class MsLibrary {
  const MsLibrary({
    this.songs = const [],
    this.setlists = const [],
    this.collections = const [],
  });

  final List<MsSong> songs;
  final List<MsGroup> setlists;
  final List<MsGroup> collections;

  MsSong? song(int id) {
    for (final s in songs) {
      if (s.id == id) return s;
    }
    return null;
  }
}

/// A named, ordered list of songs: a setlist or a collection.
class MsGroup {
  const MsGroup(this.name, this.songIds);

  final String name;
  final List<int> songIds;
}

/// The groupings a song can have values in.
enum MsField {
  artist,
  composer,
  book,
  genre,
  key,
  signature,
  year,
  sourceType,
  customGroup,

  /// forScore labels.
  label,
}

class MsSong {
  const MsSong({
    required this.id,
    required this.title,
    this.keywords = '',
    this.difficulty = 0,
    this.stars = 0,
    this.duration = 0,
    this.files = const [],
    this.audio = const [],
    this.fields = const {},
    this.bookmarks = const [],
    this.links = const [],
    this.crops = const {},
    this.notes = '',
    this.tempo,
    this.midi = const [],
  });

  final int id;
  final String title;

  /// Comma-separated keywords.
  final String keywords;

  /// 0 (none) to 3, and 0–5 stars.
  final int difficulty;
  final int stars;

  /// Seconds (0: not set).
  final int duration;

  /// In display order (Files.Id).
  final List<MsFile> files;
  final List<MsAudio> audio;
  final Map<MsField, List<String>> fields;
  final List<MsBookmark> bookmarks;
  final List<MsLink> links;

  /// By song page (0-based).
  final Map<int, MsCrop> crops;
  final String notes;

  /// Beats per minute (null: not set).
  final int? tempo;
  final List<MsMidi> midi;

  List<String> values(MsField f) => fields[f] ?? const [];
}

/// MobileSheets' file kinds (Files.Type).
enum MsFileType {
  image(0),
  pdf(1),
  text(2),
  chordPro(3),
  word(4),
  placeholder(5),
  audio(6),
  tiff(8),
  abc(11),
  other(-1);

  const MsFileType(this.code);

  final int code;

  static MsFileType of(int code) =>
      values.firstWhere((t) => t.code == code, orElse: () => other);
}

class MsFile {
  const MsFile({
    required this.id,
    required this.path,
    this.type = MsFileType.pdf,
    this.pageOrder = '',
    this.password = '',
    this.pageCount = 0,
  });

  final int id;

  /// As the library stored it: a bare name, a device path or a relative
  /// one.
  final String path;
  final MsFileType type;

  /// "1-3,5" (1-based); '' : every page in order.
  final String pageOrder;
  final String password;

  /// Pages in the file, as MobileSheets counted them (0: unknown).
  final int pageCount;

  /// The file name alone.
  String get name => path.split(RegExp(r'[/\\]')).last;

  /// Shows only page images, so ink can be placed on it.
  bool get fixedLayout =>
      type == MsFileType.pdf ||
      type == MsFileType.image ||
      type == MsFileType.tiff;
}

/// [order]'s pages, 0-based ("1-3,5" → 0, 1, 2, 4); null when it lists
/// every page. "--" counts as one dash; anything unreadable is skipped.
List<int>? expandPageOrder(String order) {
  final text = order.replaceAll('--', '-').trim();
  if (text.isEmpty) return null;
  final pages = <int>[];
  for (final part in text.split(',')) {
    final range = part.trim().split('-');
    final from = int.tryParse(range.first.trim());
    if (from == null || from < 1) continue;
    final to = range.length > 1 ? int.tryParse(range.last.trim()) : from;
    if (to == null || to < 1) continue;
    final step = to >= from ? 1 : -1;
    for (var p = from; p != to + step; p += step) {
      pages.add(p - 1);
      if (pages.length > 100000) return pages;
    }
  }
  return pages.isEmpty ? null : pages;
}

class MsAudio {
  const MsAudio({
    required this.id,
    required this.title,
    required this.path,
    this.loopStart = 0,
    this.loopEnd = 0,
    this.loopOn = false,
    this.speed = 1,
    this.pitch = 0,
  });

  final int id;
  final String title;
  final String path;

  /// A–B loop, in milliseconds.
  final int loopStart;
  final int loopEnd;
  final bool loopOn;

  /// Playback speed (1: normal) and pitch shift in semitones.
  final double speed;
  final double pitch;

  String get name => path.split(RegExp(r'[/\\]')).last;
}

class MsBookmark {
  const MsBookmark(this.name, this.page);

  final String name;

  /// Song page, 0-based.
  final int page;
}

/// A link from a spot on one song page to a spot on another, in page units.
class MsLink {
  const MsLink({
    required this.fromPage,
    required this.fromX,
    required this.fromY,
    required this.toPage,
    required this.toX,
    required this.toY,
  });

  final int fromPage;
  final double fromX;
  final double fromY;
  final int toPage;
  final double toX;
  final double toY;
}

/// A page's crop, in page units (a rectangle on the page), and rotation
/// in degrees.
class MsCrop {
  const MsCrop(this.left, this.top, this.right, this.bottom, this.rotation);

  final double left;
  final double top;
  final double right;
  final double bottom;
  final int rotation;

  /// Nothing cut off and not turned.
  bool get none => right <= left || bottom <= top;
}

/// A MIDI message sent when the song opens.
class MsMidi {
  const MsMidi({
    required this.command,
    required this.channel,
    this.msb = 0,
    this.lsb = 0,
    this.value = 0,
    this.sendMsb = false,
    this.sendLsb = false,
    this.sendValue = true,
    this.sysex = const [],
    this.label = '',
  });

  /// MobileSheets' command type (program change, control change…).
  final int command;
  final int channel;
  final int msb;
  final int lsb;
  final int value;
  final bool sendMsb;
  final bool sendLsb;
  final bool sendValue;
  final List<int> sysex;
  final String label;
}
