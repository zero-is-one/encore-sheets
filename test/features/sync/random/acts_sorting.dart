import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/midi/midi_message.dart';
import 'package:encore_sheets/core/models/music_library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/import/paper/own_papers.dart';
import 'package:encore_sheets/features/midi/midi_hub.dart';
import 'package:encore_sheets/features/reader/practice/audio_library.dart';

import 'world.dart';

/// How often each of [SortingActs.sorting] happens.
const sortingWeights = {
  'library': 3,
  'delete library': 2,
  'put in library': 4,
  'move list': 2,
  'category': 4,
  'category values': 5,
  'drop category': 2,
  'pick value': 6,
  'track': 3,
  'tempo': 2,
  'midi': 2,
  'paper': 2,
};

/// What sorts scores and setlists, and what's kept beside the pages.
extension SortingActs on World {
  /// The [n]th score, the same on every device that has the same.
  Score? score(int n, [bool Function(Score s)? where]) => pick(
    [
      for (final s in lib.scores)
        if (where?.call(s) ?? true) s,
    ]..sort((a, b) => a.uid.compareTo(b.uid)),
    n,
  );

  Setlist? list(int n) =>
      pick([...lib.setlists]..sort((a, b) => a.uid.compareTo(b.uid)), n);

  MusicLibrary _library(int n) =>
      pick([...lib.libraries]..sort((a, b) => a.uid.compareTo(b.uid)), n)!;

  /// Does [what]; null when there's nothing to do it to.
  Future<String?> sorting(String what, int a, int b, int c) async {
    final n = next();
    final l = _library(a);
    final cat = pick(l.categories, b);
    switch (what) {
      case 'library':
        if (b % 3 == 0) {
          lib.renameLibrary(l.uid, 'Library $n');
          return 'rename ${l.name} to Library $n';
        }
        if (lib.libraries.length > 2) return null;
        lib.addLibrary('Library $n');
        return 'library Library $n';
      case 'delete library':
        // The first one comes back by itself when it's the last.
        if (l.uid == MusicLibrary.starterUid || lib.hasOneLibrary) return null;
        lib.deleteLibrary(l.uid);
        return 'delete ${l.name}';
      case 'put in library':
        final x = score(b);
        if (x == null) return null;
        final on = !x.libraries.contains(l.uid);
        lib.setScoresInLibrary([x.id], l.uid, on: on);
        return '${on ? 'put' : 'take'} ${x.title} ${on ? 'in' : 'out of'} '
            '${l.name}';
      case 'move list':
        final x = list(b);
        if (x == null || x.library == l.uid) return null;
        lib.moveSetlistToLibrary(x.id, l.uid);
        return 'move ${x.name} to ${l.name}';
      case 'category':
        lib.addCategory(l.uid, 'Category $n');
        return 'category Category $n in ${l.name}';
      case 'category values':
        if (cat == null) return null;
        final value = pick(cat.values, c);
        if (value == null || n.isEven) {
          lib.addCategoryValue(l.uid, cat.uid, 'value $n');
          return 'value $n in ${cat.name}';
        }
        lib.deleteCategoryValue(l.uid, cat.uid, value);
        return 'drop $value from ${cat.name}';
      case 'drop category':
        if (cat == null) return null;
        lib.deleteCategory(l.uid, cat.uid);
        return 'drop ${cat.name}';
      case 'pick value':
        final x = score(c);
        final value = cat == null ? null : pick(cat.values, n);
        if (x == null || value == null) return null;
        final had = x.valuesIn(cat!.uid);
        final on = !had.contains(value);
        lib.update(
          x.withCategory(cat.uid, [
            for (final v in had)
              if (v != value) v,
            if (on) value,
          ]),
        );
        return '${on ? 'give' : 'take from'} ${x.title} $value';
      case 'track':
        return _track(score(b), n, off: c % 3 == 0);
      case 'tempo':
        final x = score(b);
        if (x == null) return null;
        AppStorage.write('practice/${x.id}', {
          ...?AppStorage.read('practice/${x.id}'),
          'metronome': {'bpm': 40 + n % 200},
        });
        return 'tempo of ${x.title}';
      case 'midi':
        final x = score(b);
        if (x == null) return null;
        MidiHub.shared
          ..scores[x.id] = ScoreMidi(
            messages: [
              MidiMessage(MidiKind.programChange, value: n % 128, extra: n),
            ],
          )
          ..save();
        return 'MIDI of ${x.title}';
      case 'paper':
        final own = OwnPapers.shared;
        final p = pick(own.items, b);
        if (p == null || c % 3 == 0) {
          await own.add('Paper $n', pdfOf([next()]), pages: 1);
          return 'paper Paper $n';
        }
        c % 3 == 1 ? own.rename(p.uid, 'Paper $n') : own.remove(p.uid);
        return '${c % 3 == 1 ? 'rename' : 'delete'} ${p.name}';
    }
    throw ArgumentError(what);
  }

  String? _track(Score? x, int n, {required bool off}) {
    if (x == null) return null;
    final audio = AudioLibrary.shared;
    final doc = {...?AppStorage.read('practice/${x.id}')};
    if (off && doc['track'] == null) return null;
    for (final i in audio.onScore(x.id)) {
      audio.detach(i.id, x.id);
    }
    if (off) {
      doc.remove('track');
    } else {
      final rel = 'audio/library/$now-$n.m4a';
      AppStorage.file(rel)
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('audio $n');
      audio.adopt(
        name: 'Track $n',
        file: rel,
        length: const Duration(seconds: 1),
        scores: {x.id},
      );
      doc['track'] = {'path': rel, 'name': 'Track $n', 'ms': 1000};
    }
    AppStorage.write('practice/${x.id}', doc);
    return 'track ${off ? 'off' : '$n on'} ${x.title}';
  }
}
