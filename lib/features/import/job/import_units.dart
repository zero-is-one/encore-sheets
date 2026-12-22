import 'package:file_selector/file_selector.dart';

/// What kind of file an import reads.
enum ImportKind {
  pdf,
  image,
  text,
  chordPro,
  notation,
  word,
  package,
  audio,
  unsupported;

  /// The kind of a file named [name], from its extension.
  static ImportKind of(String name) {
    final ext = extensionOf(name);
    if (ext == 'pdf') return pdf;
    if (imageExtensions.contains(ext)) return image;
    if (ext == 'txt') return text;
    if (chordProExtensions.contains(ext)) return chordPro;
    if (notationExtensions.contains(ext)) return notation;
    if (wordExtensions.contains(ext)) return word;
    if (ext == 'encorescore' || ext == 'encoresetlist') return package;
    if (audioExtensions.contains(ext)) return audio;
    return unsupported;
  }

  /// Images the app reads: JPEG and PNG as they are, the rest converted.
  static const imageExtensions = {
    'jpg',
    'jpeg',
    'png',
    'tif',
    'tiff',
    'gif',
    'bmp',
    'webp',
  };

  static const chordProExtensions = {'cho', 'chopro', 'chordpro', 'crd', 'pro'};

  /// Word documents (not the old binary .doc).
  static const wordExtensions = {'docx', 'docm', 'dotx'};

  /// Music notation the import engraves (see NotationFormat): ABC,
  /// MusicXML, MuseScore and LilyPond.
  static const notationExtensions = {
    'abc',
    'musicxml',
    'xml',
    'mxl',
    'mscx',
    'mscz',
    'ly',
  };

  static const audioExtensions = {
    'mp3',
    'm4a',
    'aac',
    'wav',
    'flac',
    'ogg',
    'opus',
    'aif',
    'aiff',
  };

  /// Every extension a score can be made from (for pickers and cloud
  /// listings), and MobileSheets and forScore backups (`importFiles`
  /// sends those to their own review).
  static Set<String> get importable => {
    'pdf',
    ...imageExtensions,
    'txt',
    ...chordProExtensions,
    ...notationExtensions,
    ...wordExtensions,
    'encorescore',
    'encoresetlist',
    'msb',
    '4sb',
  };
}

/// [name]'s extension, lower case, without the dot ('' if none).
String extensionOf(String name) {
  final dot = name.lastIndexOf('.');
  if (dot < 0 || dot == name.length - 1) return '';
  return name.substring(dot + 1).toLowerCase();
}

/// [name] without its extension.
String stemOf(String name) {
  final dot = name.lastIndexOf('.');
  return dot <= 0 ? name : name.substring(0, dot);
}

/// One thing an import makes: usually one file, or numbered images joined
/// into one score.
class ImportUnit {
  ImportUnit(this.kind, this.files, {String? name})
    : name = name ?? files.first.name;

  final ImportKind kind;
  final List<XFile> files;

  /// What the progress and results call it: the file name, or for joined
  /// images the name they share ("song_*.jpg" → "song").
  final String name;

  /// Several images joined into one score.
  bool get joined => files.length > 1;

  /// The file name a title is made from: for joined images, their shared
  /// name with the first one's extension.
  String get fileName =>
      joined ? '$name.${extensionOf(files.first.name)}' : files.single.name;
}

/// A numbered image name: what comes before the number ("song_" in
/// "song_2.jpg"), lower case, and the number (of any length: some cameras
/// and scanners write a long one).
({String prefix, BigInt number})? numberedName(String name) {
  final m = RegExp(r'^(.*?)(\d+)$').firstMatch(stemOf(name));
  if (m == null) return null;
  final prefix = m.group(1)!;
  final trimmed = prefix.replaceAll(RegExp(r'[\s_\-.()#]+$'), '');
  if (trimmed.isEmpty) return null;
  return (prefix: trimmed.toLowerCase(), number: BigInt.parse(m.group(2)!));
}

/// The units [files] import as, in the order picked. With [joinImages],
/// images whose names differ only by a number ("song_1.jpg",
/// "song_2.jpg") become one unit, in number order; every other file is a
/// unit of its own.
List<ImportUnit> importUnits(List<XFile> files, {required bool joinImages}) {
  final units = <ImportUnit>[];
  final groups = <String, List<({XFile file, BigInt number})>>{};
  final groupAt = <String, int>{};
  for (final f in files) {
    final kind = ImportKind.of(f.name);
    final numbered = kind == ImportKind.image && joinImages
        ? numberedName(f.name)
        : null;
    if (numbered == null) {
      units.add(ImportUnit(kind, [f]));
      continue;
    }
    final key = numbered.prefix;
    final group = groups[key];
    if (group == null) {
      groups[key] = [(file: f, number: numbered.number)];
      groupAt[key] = units.length;
      units.add(ImportUnit(kind, [f]));
    } else {
      group.add((file: f, number: numbered.number));
    }
  }
  for (final MapEntry(:key, value: group) in groups.entries) {
    if (group.length < 2) continue;
    group.sort((a, b) => a.number.compareTo(b.number));
    final first = group.first.file.name;
    final shared = RegExp(r'^(.*?)[\s_\-.()#]*\d+$')
        .firstMatch(stemOf(first))!
        .group(1)!;
    units[groupAt[key]!] = ImportUnit(ImportKind.image, [
      for (final g in group) g.file,
    ], name: shared);
  }
  return units;
}
