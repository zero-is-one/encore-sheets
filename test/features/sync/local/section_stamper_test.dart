import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/edit_hold.dart';
import 'package:encore_sheets/features/reader/marks/button_score.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/marks/score_openers.dart';
import 'package:encore_sheets/features/reader/practice/practice_store.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:encore_sheets/features/sync/local/section_stamper.dart';
import 'package:flutter/painting.dart' show Rect;
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart' show PdfColors;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';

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
    SectionStamper.writeSynced('marks/${s.id}', {
      'bookmarks': <Object?>[1],
    });
    await AppStorage.flush();
    expect(at(s.id, ScoreSection.details), first);
  });

  test('an edit of a document sync just wrote is dated, what sync wrote '
      'in it is not', () async {
    final [a, b, ...] = Library.shared.scores;
    final before = {for (final x in ScoreSection.values) x: at(a.id, x)};
    final midi = at(b.id, ScoreSection.midi);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    SectionStamper.writeSynced('practice/${a.id}', {
      'metronome': 90,
      'track': {'name': 'Theirs'},
    });
    SectionStamper.writeSynced('midi', {
      'scores': {
        '${b.id}': {'output': 'Theirs'},
      },
    });
    AppStorage.write('practice/${a.id}', {
      'metronome': 100,
      'track': {'name': 'Theirs'},
    });
    AppStorage.write('midi', {
      'scores': {
        '${a.id}': {'output': 'Mine'},
        '${b.id}': {'output': 'Theirs'},
      },
    });
    await AppStorage.flush();
    bool dated(ScoreSection x) => at(a.id, x).isAfter(before[x]!);
    expect(dated(ScoreSection.details), isTrue);
    expect(dated(ScoreSection.midi), isTrue);
    expect(dated(ScoreSection.audio), isFalse);
    expect(at(b.id, ScoreSection.midi), midi);
  });

  test('systems Reflow finds date nothing, those set by hand do', () async {
    await pdfrxInitialize();
    final pages = pw.Document()
      ..addPage(
        pw.Page(
          build: (_) => pw.Container(height: 100, color: PdfColors.black),
        ),
      );
    final doc = await PdfDocument.openData(await pages.save());
    addTearDown(doc.dispose);
    final s = Library.shared.scores.first;
    var marks = ScoreMarks.of(s.id);
    final before = at(s.id, ScoreSection.details);
    // Those found as a sync writes marks don't go over them.
    final searched = await EditHold.run(() async {
      final search = marks.detectZones(doc);
      SectionStamper.writeSynced('marks/${s.id}', {
        'splits': {'0': 0.4},
      });
      while (marks.findingZones) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await pumpEventQueue();
      ScoreMarks.clearCache();
      return (search,);
    });
    await searched.$1;
    await AppStorage.flush();
    expect(AppStorage.read('marks/${s.id}')!.keys, ['splits']);

    marks = ScoreMarks.of(s.id);
    await marks.detectZones(doc);
    await AppStorage.flush();
    final saved = AppStorage.read('marks/${s.id}')!['zones']! as Map;
    expect(saved['0'], hasLength(1));
    expect(at(s.id, ScoreSection.details), before);
    marks
      ..zones[0] = [const Rect.fromLTWH(0, 0, 1, .5)]
      ..changed();
    await AppStorage.flush();
    expect(at(s.id, ScoreSection.details).isAfter(before), isTrue);
  });

  test('a button that follows a page of another score dates nothing', () async {
    final [a, b, ...] = Library.shared.scores;
    ScoreMarks.of(a.id)
      ..buttons.add(
        PageButton(
          page: 0,
          at: const Offset(.5, .5),
          label: b.title,
          action: ButtonAction.openScore,
          value: formatScoreAt(b.uid, 2),
        ),
      )
      ..changed();
    await AppStorage.flush();
    final before = at(a.id, ScoreSection.details);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final openers = openersOf({b.uid});
    moveOpeners({b.uid: (page) => page + 1});
    await AppStorage.flush();
    expect(ScoreMarks.of(a.id).buttons.single.value, formatScoreAt(b.uid, 3));
    expect(at(a.id, ScoreSection.details), before);
    restoreOpeners(openers);
    await AppStorage.flush();
    expect(ScoreMarks.of(a.id).buttons.single.value, formatScoreAt(b.uid, 2));
    expect(at(a.id, ScoreSection.details), before);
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

  test('a first save of settings as they start out dates no details', () async {
    final s = Library.shared.scores.first;
    final before = at(s.id, ScoreSection.details);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final m = Metronome();
    addTearDown(m.dispose);
    // As older versions of the app save them.
    AppStorage.write('practice/${s.id}', {
      'metronome': m.toJson(),
      'takes': <Object?>[],
    });
    await AppStorage.flush();
    expect(at(s.id, ScoreSection.details), before);
    AppStorage.write('practice/${s.id}', {
      'metronome': {...m.toJson(), 'bpm': 133},
      'takes': <Object?>[],
    });
    await AppStorage.flush();
    expect(at(s.id, ScoreSection.details).isAfter(before), isTrue);
  });

  test('recording a take saves no settings nobody changed', () {
    final s = Library.shared.scores.first;
    final t = PracticeTools(scoreId: s.id);
    addTearDown(t.dispose);
    PracticeStore.save(s.id, t);
    final saved = AppStorage.read('practice/${s.id}')!;
    expect(saved.keys, isNot(contains('metronome')));
    expect(saved.keys, isNot(contains('tuner')));
  });

  test('MIDI set while what sync wrote is being saved is dated', () async {
    final [a, b, ...] = Library.shared.scores;
    final before = at(a.id, ScoreSection.midi);
    final theirs = at(b.id, ScoreSection.midi);
    final synced = {
      '${b.id}': {'output': 'Theirs'},
    };
    SectionStamper.writeSynced('midi', {'scores': synced});
    var landed = false;
    void saved(String _, Object? _) => landed = true;
    AppStorage.onSaved.add(saved);
    addTearDown(() => AppStorage.onSaved.remove(saved));
    final flushed = AppStorage.flush();
    await pumpEventQueue(times: 1);
    expect(landed, isFalse);
    AppStorage.write('midi', {
      'scores': {
        ...synced,
        '${a.id}': {'output': 'Mine'},
      },
    });
    await flushed;
    await AppStorage.flush();
    expect(at(a.id, ScoreSection.midi).isAfter(before), isTrue);
    expect(at(b.id, ScoreSection.midi), theirs);
  });
}
