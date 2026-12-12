import 'package:material_ui/material_ui.dart';

import '../../../../core/storage/app_storage.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../reader/annotation/annotation_session.dart';
import '../../../reader/annotation/ink/ink_model.dart';
import '../../../reader/marks/score_marks.dart';
import '../other_app.dart';
import 'msb_ink.dart';
import 'msb_ink_convert.dart';
import 'msb_model.dart';
import 'msb_pages.dart';

/// A score's pages as the song's marks need them: where each song page
/// is, and each score page's size in points.
typedef MsTarget = ({
  int scoreId,
  MsLayout layout,
  List<({double width, double height})> sizes,
});

/// Saves [song]'s bookmarks, links and crops on score [t].
void addSongMarks(MsSong song, MsTarget t, {required bool bookmarks}) {
  final marks = ScoreMarks.of(t.scoreId);
  if (bookmarks) {
    for (final b in song.bookmarks) {
      final page = t.layout[b.page];
      if (page == null) continue;
      marks.bookmarks.add(
        Bookmark(
          title: b.name.isEmpty ? song.title : b.name,
          start: page,
          color: EncoreColors.amber,
        ),
      );
    }
    for (final (i, l) in song.links.indexed) {
      final from = t.layout[l.fromPage];
      final to = t.layout[l.toPage];
      if (from == null || to == null) continue;
      marks.links.add(
        JumpLink(
          label: '${i + 1}',
          from: from,
          at: _fraction(t, from, l.fromX, l.fromY),
          to: to,
          landing: _fraction(t, to, l.toX, l.toY),
        ),
      );
    }
  }
  for (final MapEntry(key: songPage, value: c) in song.crops.entries) {
    final page = t.layout[songPage];
    if (page == null || c.none || page >= t.sizes.length) continue;
    final size = t.sizes[page];
    final r = Rect.fromLTRB(
      c.left / size.width,
      c.top / size.height,
      c.right / size.width,
      c.bottom / size.height,
    ).intersect(const Rect.fromLTRB(0, 0, 1, 1));
    // A crop of the whole page is no crop.
    if (r.width >= 0.995 && r.height >= 0.995) continue;
    if (r.width <= 0.01 || r.height <= 0.01) continue;
    marks.crops[page] = r;
  }
  marks.changed();
}

Offset _fraction(MsTarget t, int page, double x, double y) {
  if (page >= t.sizes.length) return const Offset(0.5, 0.5);
  final s = t.sizes[page];
  return Offset((x / s.width).clamp(0.0, 1.0), (y / s.height).clamp(0.0, 1.0));
}

/// Turns [read] (a song's marks) into ink on score [t], noting in
/// [result] what was left out. [layerOf] gives the Encore layer for a
/// MobileSheets layer name; [imageStamp] the picture id for a custom
/// stamp.
void addSongInk(
  ({List<MsMark> marks, Map<int, List<MsLayer>> layers, int skipped}) read,
  MsSong song,
  MsTarget t,
  OtherAppResult result, {
  required int Function(String name) layerOf,
  MsImageStamp? Function(MsStamp s)? imageStamp,
}) {
  result.note(OtherAppNote.unreadMarks, read.skipped);
  final pages = <int, List<InkItem>>{};
  for (final m in read.marks) {
    final page = t.layout[m.page];
    if (page == null || page >= t.sizes.length) {
      result.note(OtherAppNote.orphanMarks);
      continue;
    }
    if (!t.layout.fixed[m.page]) {
      result.note(OtherAppNote.reflowedMarks);
      continue;
    }
    final layers = read.layers[m.page] ?? const [];
    // A layer outside the page's list drops the mark, as in MobileSheets.
    if (layers.isNotEmpty && m.layer >= layers.length) {
      result.note(OtherAppNote.unreadMarks);
      continue;
    }
    final layerName = layers.isEmpty ? '' : layers[m.layer].name;
    final size = t.sizes[page];
    final crop = song.crops[m.page];
    final cropped = crop != null && !crop.none;
    final frame = (
      width: size.width,
      height: size.height,
      left: cropped ? crop.left : 0.0,
      top: cropped ? crop.top : 0.0,
    );
    pages
        .putIfAbsent(page, () => [])
        .addAll(
          convertMark(
            m,
            frame,
            layer: layerOf(layerName),
            imageStamp: imageStamp,
            skipped: (_) => result.note(OtherAppNote.unknownStamps),
          ),
        );
  }
  if (pages.isEmpty) return;
  final ink = ScoreInk.of(t.scoreId);
  for (final MapEntry(key: page, value: items) in pages.entries) {
    ink.setPage(page, [...ink.on(page), ...items]);
  }
}

/// Encore's layer for MobileSheets layers called [name]: the first
/// (default) layer for the usual single layer, else one of the same name,
/// made when there's none.
int encoreLayer(String name) {
  final layers = AnnotationSession.layers;
  final n = name.trim();
  if (n.isEmpty || RegExp(r'^layer\s*1$', caseSensitive: false).hasMatch(n)) {
    return layers.isEmpty ? 0 : layers.first.id;
  }
  for (final l in layers) {
    if (l.name.toLowerCase() == n.toLowerCase()) return l.id;
  }
  final l = AnnotationLayer(n);
  layers.add(l);
  return l.id;
}

/// Saves [song]'s tempo and time signature as score [id]'s metronome,
/// and its first track's player settings.
void addPractice(MsSong song, int id, {String? audioId, MsAudio? audio}) {
  final meter = _beats(song.values(MsField.signature).firstOrNull ?? '');
  if (song.tempo == null && meter == null && audioId == null) return;
  final doc = 'practice/$id';
  final had = AppStorage.read(doc) ?? const <String, Object?>{};
  final metronome = {
    ...?(had['metronome'] as Map?)?.cast<String, Object?>(),
    if (song.tempo case final bpm?) 'bpm': bpm.clamp(20, 400),
    'meter': ?meter,
  };
  AppStorage.write(doc, {
    ...had,
    if (metronome.isNotEmpty) 'metronome': metronome,
    if (audioId != null && audio != null)
      'player': {
        ...?(had['player'] as Map?)?.cast<String, Object?>(),
        'speed': audio.speed.clamp(0.25, 2.0),
        'pitch': audio.pitch.round().clamp(-12, 12),
        'loopOn': audio.loopOn,
        if (audio.loopEnd > audio.loopStart) ...{
          'loopA': audio.loopStart,
          'loopB': audio.loopEnd,
        },
        'current': 'lib:$audioId',
      },
  });
}

/// Beats in a bar of time signature [sig] ("3/4" → 3), or null.
int? _beats(String sig) {
  final m = RegExp(r'^\s*(\d+)\s*/\s*\d+').firstMatch(sig);
  final n = m == null ? null : int.tryParse(m.group(1)!);
  return n == null || n < 1 || n > 16 ? null : n;
}
