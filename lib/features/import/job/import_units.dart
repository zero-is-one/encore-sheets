import 'package:file_selector/file_selector.dart';

import '../../../core/library/pdf_sources.dart';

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
  /// sends those to their own review). What the system offers the app for
  /// goes by its own lists: keep both Info.plist files, AndroidManifest.xml
  /// and windows/runner/incoming_files.cpp in step.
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

/// A numbered image name: what comes before the number ("song" in
/// "song_2.jpg" and "song (2).jpg"), and the number (of any length: some
/// cameras and scanners write a long one).
({String shared, BigInt number})? numberedName(String name) {
  final m = RegExp(r'^(.*?)(?:(\d+)|\((\d+)\))$').firstMatch(stemOf(name));
  if (m == null) return null;
  final shared = _trimmed(m.group(1)!);
  if (shared.isEmpty) return null;
  return (shared: shared, number: BigInt.parse(m.group(2) ?? m.group(3)!));
}

/// [name] without the marks before a number at its end.
String _trimmed(String name) => name.replaceAll(RegExp(r'[\s_\-.()#]+$'), '');

/// The units [files] import as, in the order picked. With [joinImages],
/// images whose names differ only by a number ("song_1.jpg",
/// "song_2.jpg") and that come from one folder become one unit, in number order, after the one named the
/// same without a number ("song.jpg"), if there is; every other file is a
/// unit of its own.
List<ImportUnit> importUnits(List<XFile> files, {required bool joinImages}) {
  final groups = joinImages ? _numberedGroups(files) : const <_Numbered>[];
  final groupOf = {
    for (final group in groups)
      for (final g in group) g.file: group,
  };
  final units = <ImportUnit>[];
  final made = <_Numbered>{};
  for (final f in files) {
    final group = groupOf[f];
    if (group == null) {
      units.add(ImportUnit(ImportKind.of(f.name), [f]));
    } else if (made.add(group)) {
      units.add(
        ImportUnit(ImportKind.image, [
          for (final g in group) g.file,
        ], name: group.first.shared),
      );
    }
  }
  return units;
}

typedef _Numbered = List<({XFile file, String shared, BigInt number})>;

/// What tells the images named [shared] in [f]'s folder from those named so
/// in another: only the cloud browser takes files from several.
String _groupKey(XFile f, String shared) {
  final from = fileSources[f];
  return [from?.account, from?.folder, shared.toLowerCase()].join('\n');
}

/// The images of [files] that belong together, each group in number order.
List<_Numbered> _numberedGroups(List<XFile> files) {
  final groups = <String, _Numbered>{};
  final others = <XFile>[];
  for (final f in files) {
    if (ImportKind.of(f.name) != ImportKind.image) continue;
    if (numberedName(f.name) case (:final shared, :final number)) {
      groups.putIfAbsent(_groupKey(f, shared), () => []).add((
        file: f,
        shared: shared,
        number: number,
      ));
    } else {
      others.add(f);
    }
  }

  /// Puts [f] first in the group of images named as it is, with a number
  /// after that. False when there is none.
  bool goesFirst(XFile f) {
    final shared = _trimmed(stemOf(f.name));
    final group = groups[_groupKey(f, shared)];
    if (group == null) return false;
    group.add((file: f, shared: shared, number: -BigInt.one));
    return true;
  }

  // "Scan_20250102.jpg" is the first of "Scan_20250102 (2).jpg"…, unless
  // other images are numbered as it is ("Scan_1.jpg", "Scan_2.jpg").
  for (final MapEntry(:key, value: group) in groups.entries.toList()) {
    if (group.length == 1 && goesFirst(group.single.file)) groups.remove(key);
  }
  others.forEach(goesFirst);
  return [
    for (final group in groups.values)
      if (group.length > 1) group..sort((a, b) => a.number.compareTo(b.number)),
  ];
}
