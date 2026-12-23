import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../../../core/storage/app_storage.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../reader/annotation/ink/ink_json.dart';
import '../../../reader/annotation/ink/ink_model.dart';
import '../../../reader/annotation/layers/score_layers.dart';
import '../../../reader/marks/score_marks.dart';
import '../../../reader/practice/audio_library.dart';
import '../../../reader/practice/practice_store.dart';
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

/// Saves [song]'s bookmarks, links and crops on score [t]. Ones the score
/// already has (an earlier import of the same backup) aren't added again,
/// and a page it has its own crop for keeps it.
void addSongMarks(MsSong song, MsTarget t, {required bool bookmarks}) {
  final marks = ScoreMarks.of(t.scoreId);
  if (bookmarks) {
    for (final b in song.bookmarks) {
      final page = t.layout[b.page];
      if (page == null) continue;
      addPageBookmark(marks, b.name.isEmpty ? song.title : b.name, page);
    }
    for (final (i, l) in song.links.indexed) {
      final from = t.layout[l.fromPage];
      final to = t.layout[l.toPage];
      if (from == null || to == null) continue;
      final at = _fraction(t, from, l.fromX, l.fromY);
      final landing = _fraction(t, to, l.toX, l.toY);
      final had = marks.links.any(
        (k) =>
            k.from == from &&
            k.to == to &&
            (k.at - at).distance < 0.001 &&
            (k.landing - landing).distance < 0.001,
      );
      if (had) continue;
      marks.links.add(
        JumpLink(
          label: '${i + 1}',
          from: from,
          at: at,
          to: to,
          landing: landing,
        ),
      );
    }
  }
  for (final MapEntry(key: songPage, value: c) in song.crops.entries) {
    final page = t.layout[songPage];
    if (page == null || c.none || page >= t.sizes.length) continue;
    if (marks.crops.containsKey(page)) continue;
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

/// Adds a bookmark called [title] on [page] to [marks], unless it has one
/// of that name there already.
void addPageBookmark(ScoreMarks marks, String title, int page) {
  final had = marks.bookmarks.any(
    (b) => !b.ownItem && b.start == page && b.end == null && b.title == title,
  );
  if (had) return;
  marks.bookmarks.add(
    Bookmark(title: title, start: page, color: EncoreColors.amber),
  );
}

Offset _fraction(MsTarget t, int page, double x, double y) {
  if (page >= t.sizes.length) return const Offset(0.5, 0.5);
  final s = t.sizes[page];
  return Offset((x / s.width).clamp(0.0, 1.0), (y / s.height).clamp(0.0, 1.0));
}

/// Turns [read] (a song's marks) into ink on score [t], noting in
/// [result] what was left out. [imageStamp] gives the picture id for a
/// custom stamp.
void addSongInk(
  ({List<MsMark> marks, Map<int, List<MsLayer>> layers, int skipped}) read,
  MsSong song,
  MsTarget t,
  OtherAppResult result, {
  MsImageStamp? Function(MsStamp s)? imageStamp,
}) {
  result.note(OtherAppNote.unreadMarks, read.skipped);
  final ink = ScoreInk.of(t.scoreId);
  final pages = <int, List<InkItem>>{};
  // The layers whose marks show in MobileSheets, on some page at least.
  final shown = {
    for (final m in read.marks)
      if (read.layers[m.page]?.elementAtOrNull(m.layer) case final l?
          when l.visible)
        l.name.toLowerCase(),
  };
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
    // A mark on a layer outside the page's list is left out and noted.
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
            layer: encoreLayer(
              ink,
              layerName,
              visible:
                  layers.isEmpty || shown.contains(layerName.toLowerCase()),
            ),
            imageStamp: imageStamp,
            skipped: (_) => result.note(OtherAppNote.unknownStamps),
          ),
        );
  }
  if (pages.isEmpty) return;
  for (final MapEntry(key: page, value: items) in pages.entries) {
    // Marks the page already has (an earlier import of the same backup)
    // aren't added again.
    final had = {for (final i in ink.on(page)) _inkKey(i)};
    final fresh = [
      for (final i in items)
        if (!had.contains(_inkKey(i))) i,
    ];
    if (fresh.isEmpty) continue;
    ink.setPage(page, [...ink.on(page), ...fresh]);
  }
}

/// [i] as it's saved, so a mark read back from storage matches the same
/// mark made again.
String _inkKey(InkItem i) => jsonEncode(
  inkToJson({
    0: [i],
  })['0'],
);

/// The id of the layer of score [ink] for a MobileSheets layer called
/// [name]. MobileSheets keeps layers with each song, so a named one becomes
/// the score's own, made when there's none of that name; a shared layer of
/// that name is used if there is one (earlier imports made those). The
/// usual single layer is the shared default, or the bottom one. Only a
/// layer made here can start hidden (not [visible]).
int encoreLayer(ScoreInk ink, String name, {bool visible = true}) {
  final n = name.trim();
  if (n.isEmpty || RegExp(r'^layer\s*1$', caseSensitive: false).hasMatch(n)) {
    return (SharedLayers.byId(0) ?? ink.layers.last).id;
  }
  for (final l in ink.layers) {
    if (l.name.toLowerCase() == n.toLowerCase()) return l.id;
  }
  final l = AnnotationLayer(n, visible: visible);
  ink.addOwnLayer(l);
  return l.id;
}

/// Saves [song]'s tempo and time signature as score [id]'s metronome,
/// and its first track's player settings. [existing]: the score was
/// already in the library; a tempo or meter it has stays, and so does the
/// track it plays, with its settings.
void addPractice(
  MsSong song,
  int id, {
  String? audioId,
  MsAudio? audio,
  bool existing = false,
}) {
  final meter = _beats(song.values(MsField.signature).firstOrNull ?? '');
  if (song.tempo == null && meter == null && audioId == null) return;
  final doc = 'practice/$id';
  final had = AppStorage.read(doc) ?? const <String, Object?>{};
  final kept = (had['metronome'] as Map?)?.cast<String, Object?>() ?? {};
  final read = {
    if (song.tempo case final bpm?) 'bpm': bpm.clamp(20, 400),
    'meter': ?meter,
  };
  // Later entries win: the backup's over what's kept, or the other way
  // round for a score that was already here.
  final metronome = existing ? {...read, ...kept} : {...kept, ...read};
  final player = {...?(had['player'] as Map?)?.cast<String, Object?>()};
  final plays =
      audioId != null && audio != null && !(existing && _hasTrack(id, had));
  if (player['current'] != 'lib:$audioId') {
    // Another track's.
    player
      ..remove('loopA')
      ..remove('loopB');
  }
  AppStorage.write(doc, {
    ...had,
    if (metronome.isNotEmpty) 'metronome': metronome,
    if (plays)
      'player': {
        ...player,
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
  PracticeStore.takeImported(id, track: plays);
}

/// Whether score [id] has a track or take to play in its [saved] practice
/// settings (one still on it).
bool _hasTrack(int id, Map<String, Object?> saved) {
  if (saved['track'] is Map) return true;
  final current = (saved['player'] as Map?)?['current'];
  if (current is! String) return false;
  return !current.startsWith('lib:') ||
      AudioLibrary.shared.onScore(id).any((a) => 'lib:${a.id}' == current);
}

/// The id of a track called [name] already on score [id] (an earlier
/// import of the same backup), or null.
String? audioOnScore(int id, String name) => AudioLibrary.shared
    .onScore(id)
    .where((a) => a.name == name)
    .firstOrNull
    ?.id;

/// Beats in a bar of time signature [sig] ("3/4" → 3), or null.
int? _beats(String sig) {
  final m = RegExp(r'^\s*(\d+)\s*/\s*\d+').firstMatch(sig);
  final n = m == null ? null : int.tryParse(m.group(1)!);
  return n == null || n < 1 || n > 16 ? null : n;
}
