import 'package:crypto/crypto.dart';

import 'msb_file.dart';
import 'msb_model.dart';

/// What a stored file is: its bytes' place, SHA-1 and (PDFs) page count.
typedef MsStored = ({MsbBlob blob, String sha, int pages});

/// How a song becomes a score.
sealed class MsPlan {
  const MsPlan();
}

/// Its files aren't in the backup.
class MsMissing extends MsPlan {
  const MsMissing();
}

/// The song is a whole PDF of its own: imported as it is.
class MsWhole extends MsPlan {
  const MsWhole(this.file, this.stored);

  final MsFile file;
  final MsStored stored;
}

/// The song is pages [from]–[to] (0-based) of a PDF other songs share:
/// an item of the score made from that PDF.
class MsItem extends MsPlan {
  const MsItem(this.file, this.stored, this.from, this.to);

  final MsFile file;
  final MsStored stored;
  final int from;
  final int to;
}

/// The song's pages are put together into a PDF of its own: several
/// files, pages left out or reordered, turned pages, or non-PDF files.
class MsBuilt extends MsPlan {
  const MsBuilt(this.files, this.fingerprint, {this.missing = 0});

  /// The song's files the backup holds, in order.
  final List<(MsFile, MsStored)> files;

  /// Names what the PDF is made of, to find it again.
  final String fingerprint;

  /// Files of the song the backup doesn't hold.
  final int missing;
}

/// Files a song shows pages of (not placeholders or audio).
List<MsFile> songFiles(MsSong s) => [
  for (final f in s.files)
    if (f.type != MsFileType.placeholder &&
        f.type != MsFileType.audio &&
        f.type != MsFileType.other)
      f,
];

/// Quarter turns a crop's rotation means (degrees, or turns 1–3).
int quarterTurns(int rotation) =>
    (rotation >= 4 ? rotation ~/ 90 : rotation) % 4;

/// Decides how [song] comes in. [stored] has every file the backup holds
/// (by Files.Id); [users] counts the songs using each stored file (by
/// SHA-1).
MsPlan planSong(
  MsSong song,
  Map<int, MsStored> stored,
  Map<String, int> users,
) {
  final files = songFiles(song);
  final held = [
    for (final f in files)
      if (stored[f.id] case final s?) (f, s),
  ];
  if (held.isEmpty) return const MsMissing();
  final turned = song.crops.values.any((c) => quarterTurns(c.rotation) != 0);
  if (held.length == 1 && files.length == 1 && !turned) {
    final (f, s) = held.single;
    if (f.type == MsFileType.pdf && f.password.isEmpty && s.pages > 0) {
      final order =
          expandPageOrder(f.pageOrder) ?? [for (var i = 0; i < s.pages; i++) i];
      final run = _run(order, s.pages);
      if (run != null) {
        final (from, to) = run;
        if ((users[s.sha] ?? 0) > 1) return MsItem(f, s, from, to);
        if (from == 0 && to == s.pages - 1) return MsWhole(f, s);
      }
    }
  }
  final key = [
    for (final (f, s) in held) '${s.sha}:${f.type.code}:${f.pageOrder}',
    for (final e in song.crops.entries)
      if (quarterTurns(e.value.rotation) != 0)
        'r${e.key}:${quarterTurns(e.value.rotation)}',
  ].join('|');
  return MsBuilt(
    held,
    'msb:${sha1.convert(key.codeUnits)}',
    missing: files.length - held.length,
  );
}

/// [order] as one ascending run of pages within [pages], or null.
(int, int)? _run(List<int> order, int pages) {
  if (order.isEmpty) return null;
  for (var i = 1; i < order.length; i++) {
    if (order[i] != order[i - 1] + 1) return null;
  }
  if (order.first < 0 || order.last >= pages) return null;
  return (order.first, order.last);
}
