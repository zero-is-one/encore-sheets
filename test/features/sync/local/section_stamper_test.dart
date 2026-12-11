import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/sync/local/section_stamper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-stamps-');
    await AppStorage.init(dir: tmp);
    await Library.load();
    await Library.replaceWith(Library.sample());
    SectionStamper.install();
  });

  tearDown(() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    tmp.deleteSync(recursive: true);
  });

  DateTime at(int id, ScoreSection s) => Library.shared.byId(id).editedAt(s);

  test('only the scores whose MIDI changed are dated', () async {
    final [a, b, ...] = Library.shared.scores;
    AppStorage.write('midi', {
      'scores': {
        '${a.id}': {'output': 'Synth'},
        '${b.id}': {'output': 'Lights'},
      },
    });
    await AppStorage.flush();
    final aBefore = at(a.id, ScoreSection.midi);
    final bBefore = at(b.id, ScoreSection.midi);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    AppStorage.write('midi', {
      'scores': {
        '${a.id}': {'output': 'Synth'},
        '${b.id}': {'output': 'Organ'},
      },
    });
    await AppStorage.flush();
    expect(at(a.id, ScoreSection.midi), aBefore);
    expect(at(b.id, ScoreSection.midi).isAfter(bBefore), isTrue);
  });

  test('a save that changes nothing, or a synced one, dates nothing', () async {
    final s = Library.shared.scores.first;
    AppStorage.write('marks/${s.id}', {'bookmarks': <Object?>[]});
    await AppStorage.flush();
    final first = at(s.id, ScoreSection.details);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    AppStorage.write('marks/${s.id}', {'bookmarks': <Object?>[]});
    await AppStorage.flush();
    expect(at(s.id, ScoreSection.details), first);
    await SectionStamper.quietly(() async {
      AppStorage.write('marks/${s.id}', {
        'bookmarks': <Object?>[1],
      });
      await AppStorage.flush();
    });
    expect(at(s.id, ScoreSection.details), first);
  });

  test('practice dates details or audio by what changed', () async {
    final s = Library.shared.scores.first;
    AppStorage.write('practice/${s.id}', {'metronome': 90});
    await AppStorage.flush();
    final audio = at(s.id, ScoreSection.audio);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    AppStorage.write('practice/${s.id}', {'metronome': 100});
    await AppStorage.flush();
    expect(at(s.id, ScoreSection.audio), audio);
    expect(at(s.id, ScoreSection.details).isAfter(audio), isTrue);
  });
}
