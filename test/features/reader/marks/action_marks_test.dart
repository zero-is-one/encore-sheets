import 'dart:convert';
import 'dart:ui' show Rect;

import 'package:encore_sheets/core/midi/midi_message.dart';
import 'package:encore_sheets/features/reader/marks/action_buttons_editor.dart';
import 'package:encore_sheets/features/reader/marks/button_score.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/marks/score_marks_json.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('page edits keep pasted music only when both pages survive', () {
    const rect = Rect.fromLTWH(0.1, 0.2, 0.3, 0.4);
    const at = Offset(0.3, 0.5);
    final m = ScoreMarks.empty(1)
      ..cuts.add((page: 0, rect: rect))
      ..pastes.addAll([
        PastedMusic(from: 0, rect: rect, page: 2, at: at),
        PastedMusic(from: 1, rect: rect, page: 2, at: at),
        PastedMusic(from: 0, rect: rect, page: 1, at: at),
      ])
      ..remapPages([2, null, 0, 2]);
    final back = marksFromJson(1, marksToJson(m));
    final p = back.pastes.single;
    expect((p.from, p.page, p.rect, p.at), (2, 0, rect, at));
    expect(back.cuts.single, (page: 2, rect: rect));
  });

  test('links keep their colour and size, buttons their size and MIDI', () {
    final m = ScoreMarks.empty(1)
      ..links.add(
        JumpLink(
          label: 'D.S.',
          from: 2,
          at: const Offset(0.7, 0.9),
          to: 0,
          landing: const Offset(0.1, 0.3),
          color: linkColors[3],
          size: 30,
        ),
      )
      ..buttons.add(
        PageButton(
          page: 1,
          at: const Offset(0.5, 0.5),
          label: 'Strings',
          action: ButtonAction.midi,
          size: ButtonSize.large,
          midi: [const MidiMessage(MidiKind.programChange, value: 48)],
        ),
      );
    final back = marksFromJson(1, marksToJson(m));
    final l = back.links.single;
    expect(l.color, linkColors[3]);
    expect(l.size, 30);
    expect(l.landing, const Offset(0.1, 0.3));
    final b = back.buttons.single;
    expect(b.size, ButtonSize.large);
    expect(b.midi.single.hex, m.buttons.single.midi.single.hex);
  });

  test('a written note keeps its text when saved, shared and copied', () {
    const text = 'Breathe before the F♯.\n\n"Watch" the cello.';
    final m = ScoreMarks.empty(1)
      ..buttons.add(
        PageButton(
          page: 2,
          at: const Offset(0.2, 0.3),
          label: 'Bar 12',
          action: ButtonAction.note,
          value: text,
        ),
      );
    final json = jsonDecode(jsonEncode(marksToJson(m))) as Map;
    final b = marksFromJson(1, json.cast()).buttons.single;
    expect((b.action, b.label, b.value), (ButtonAction.note, 'Bar 12', text));
    final copy = ScoreMarks.empty(2)..copyFrom(m);
    expect(copy.buttons.single.value, text);
  });

  test('a go to page button follows its page when pages move', () {
    final m = ScoreMarks.empty(1)
      ..buttons.add(
        PageButton(
          page: 0,
          at: Offset.zero,
          label: '',
          action: ButtonAction.page,
          value: '3',
        ),
      );
    // Page 3 (index 2) moves to the front.
    m.remapPages([2, 0, 1]);
    expect(m.buttons.single.value, '1');
    expect(m.buttons.single.page, 1);
  });

  group('the Buttons editor', () {
    test('a link: tap its start, then where it lands', () {
      final m = ScoreMarks.empty(1);
      final e = ActionButtonsEditor(m)..startLink('To Coda');
      expect(e.tapPage(2, const Offset(0.8, 0.9)), isNull);
      expect(e.placing, Placing.linkLanding);
      final l = e.tapPage(4, const Offset(0.1, 0.2))!;
      expect((l.from, l.to, l.label), (2, 4, 'To Coda'));
      expect(l.color, linkColors[0]);
      expect(e.selectedLink, l);
      expect(e.placing, Placing.nothing);
    });

    test('re-aiming keeps the start and moves the landing', () {
      final l = JumpLink(
        label: 'a',
        from: 3,
        at: const Offset(0.5, 0.5),
        to: 0,
      );
      final m = ScoreMarks.empty(1)..links.add(l);
      ActionButtonsEditor(m)
        ..reaimLink(l)
        ..tapPage(1, const Offset(0.2, 0.4));
      expect(
        (l.from, l.at, l.to, l.landing),
        (3, const Offset(0.5, 0.5), 1, const Offset(0.2, 0.4)),
      );
    });

    test('undo and discard bring links and buttons back', () {
      final m = ScoreMarks.empty(1);
      final e = ActionButtonsEditor(m)
        ..placeButton(ButtonAction.tempo, 0, Offset.zero, label: 'Tempo');
      e.placeButton(
        ButtonAction.metronome,
        1,
        const Offset(0.5, 0.5),
        label: '',
      );
      expect(m.buttons, hasLength(2));
      e.undo();
      expect(m.buttons.single.label, 'Tempo');
      e.discard();
      expect(m.buttons, isEmpty);
      expect(e.canUndo, isFalse);
    });

    test('reordering links changes the order pedals follow', () {
      final a = JumpLink(label: 'a', from: 0, at: Offset.zero, to: 1);
      final b = JumpLink(label: 'b', from: 1, at: Offset.zero, to: 2);
      final c = JumpLink(label: 'c', from: 2, at: Offset.zero, to: 3);
      final m = ScoreMarks.empty(1)..links.addAll([a, b, c]);
      ActionButtonsEditor(m).moveLink(0, 2);
      expect(m.links, [b, c, a]);
    });
  });

  test('clock times read as durations', () {
    expect(parseClock('1:05'), const Duration(seconds: 65));
    expect(parseClock('90'), const Duration(seconds: 90));
    expect(parseClock('x'), isNull);
    expect(parseScoreAt(formatScoreAt('a-1', 4)), (ref: 'a-1', page: 4));
  });
}
