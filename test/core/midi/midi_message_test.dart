import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/midi/midi_message.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _en = lookupAppLocalizations(const Locale('en'));

void main() {
  test('messages read as a label and hex', () {
    final pc = MidiMessage.preset(MidiKind.programChange);
    expect(pc.label(_en), 'Program change · ch 1 · 5');
    expect(pc.hex, 'C0 05');
    expect(
      MidiMessage.preset(MidiKind.noteOn).label(_en),
      'Note on · ch 1 · C4',
    );
    expect(MidiMessage.preset(MidiKind.bankProgram).hex, 'B0 00 00 C0 05');
  });

  test('bytes read back as the kind they spell', () {
    for (final k in MidiKind.values) {
      final m = MidiMessage.preset(k);
      final back = MidiMessage.fromBytes(m.data);
      expect(back.kind, k);
      expect(back, m);
      expect(MidiMessage.fromJson(m.toJson()), m);
    }
    final cc = MidiMessage.fromBytes([0xB3, 64, 127]);
    expect(cc.channel, 4);
    expect(cc.triggerLabel(_en), 'CC 64 · ch 4');
    expect(
      MidiMessage.fromBytes([0x90, 62, 90]).triggerLabel(_en),
      'Note D4 · ch 1',
    );
    expect(MidiMessage.fromBytes([0xF0, 1, 0xF7]).kind, MidiKind.customHex);
  });
}
