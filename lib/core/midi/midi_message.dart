import '../l10n/l10n.dart';

/// Kinds of MIDI message a score can send, offered as presets by "Add
/// message".
enum MidiKind {
  programChange,
  controlChange,
  bankProgram,
  noteOn,
  customHex;

  String label(AppLocalizations l10n) => switch (this) {
    programChange => l10n.midiKindProgramChange,
    controlChange => l10n.midiKindControlChange,
    bankProgram => l10n.midiKindBankProgram,
    noteOn => l10n.midiKindNoteOn,
    customHex => l10n.midiKindCustomHex,
  };
}

/// One MIDI message. [value] is the program, controller or note; [extra]
/// the controller value, bank or velocity. A custom message is just its
/// [bytes].
class MidiMessage {
  const MidiMessage(
    this.kind, {
    this.channel = 1,
    this.value = 0,
    this.extra = 0,
    this.bytes = const [],
  });

  /// The preset's starting message.
  factory MidiMessage.preset(MidiKind kind) => switch (kind) {
    MidiKind.programChange => const MidiMessage(
      MidiKind.programChange,
      value: 5,
    ),
    MidiKind.controlChange => const MidiMessage(
      MidiKind.controlChange,
      value: 7,
      extra: 100,
    ),
    MidiKind.bankProgram => const MidiMessage(MidiKind.bankProgram, value: 5),
    MidiKind.noteOn => const MidiMessage(
      MidiKind.noteOn,
      value: 60,
      extra: 100,
    ),
    MidiKind.customHex => const MidiMessage(
      MidiKind.customHex,
      bytes: [0xF0, 0x7E, 0x7F, 0x06, 0x01, 0xF7],
    ),
  };

  /// The message [data] spells, as the kind it reads as (anything else is
  /// custom).
  factory MidiMessage.fromBytes(List<int> data) {
    if (data.isEmpty) return const MidiMessage(MidiKind.customHex);
    final channel = (data[0] & 0x0F) + 1;
    int at(int i) => i < data.length ? data[i] & 0x7F : 0;
    return switch ((data[0] & 0xF0, data.length)) {
      (0xC0, 2) => MidiMessage(
        MidiKind.programChange,
        channel: channel,
        value: at(1),
      ),
      (0xB0, 3) => MidiMessage(
        MidiKind.controlChange,
        channel: channel,
        value: at(1),
        extra: at(2),
      ),
      (0xB0, 5) when at(1) == 0 && data[3] & 0xF0 == 0xC0 => MidiMessage(
        MidiKind.bankProgram,
        channel: channel,
        value: at(4),
        extra: at(2),
      ),
      (0x90, 3) => MidiMessage(
        MidiKind.noteOn,
        channel: channel,
        value: at(1),
        extra: at(2),
      ),
      _ => MidiMessage(MidiKind.customHex, bytes: List.unmodifiable(data)),
    };
  }

  factory MidiMessage.fromJson(Map<String, Object?> j) => MidiMessage.fromBytes(
    [for (final b in (j['bytes'] as List?) ?? const []) (b as num).toInt()],
  );

  Map<String, Object?> toJson() => {'bytes': data};

  final MidiKind kind;

  /// 1-based channel.
  final int channel;
  final int value;
  final int extra;
  final List<int> bytes;

  static const _notes = [
    'C', 'C♯', 'D', 'E♭', 'E', 'F', 'F♯', 'G', 'A♭', 'A', 'B♭', 'B', //
  ];

  /// The note's name and octave: "C4" (notation, not translated).
  String get _note => '${_notes[value % 12]}${value ~/ 12 - 1}';

  /// "Program change · ch 1 · 5".
  String label(AppLocalizations l10n) => switch (kind) {
    MidiKind.programChange => l10n.midiLabelProgramChange(channel, value),
    MidiKind.controlChange => l10n.midiLabelControlChange(
      channel,
      value,
      extra,
    ),
    MidiKind.bankProgram => l10n.midiLabelBankProgram(extra, channel, value),
    MidiKind.noteOn => l10n.midiLabelNoteOn(channel, _note),
    MidiKind.customHex => l10n.midiLabelCustom,
  };

  /// Short name for an incoming trigger: "Note C4 · ch 1", "CC 64 · ch 1",
  /// "Program 5 · ch 1", or the hex.
  String triggerLabel(AppLocalizations l10n) => switch (kind) {
    MidiKind.programChange => l10n.midiTriggerProgram(value, channel),
    MidiKind.controlChange => l10n.midiTriggerControl(value, channel),
    MidiKind.noteOn => l10n.midiTriggerNote(_note, channel),
    _ => hex,
  };

  /// The raw bytes.
  List<int> get data {
    final c = (channel - 1) & 0x0F;
    return switch (kind) {
      MidiKind.programChange => [0xC0 | c, value],
      MidiKind.controlChange => [0xB0 | c, value, extra],
      MidiKind.bankProgram => [0xB0 | c, 0x00, extra, 0xC0 | c, value],
      MidiKind.noteOn => [0x90 | c, value, extra],
      MidiKind.customHex => bytes,
    };
  }

  @override
  bool operator ==(Object other) => other is MidiMessage && other.hex == hex;

  @override
  int get hashCode => hex.hashCode;

  /// "C0 05".
  String get hex => data
      .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
      .join(' ');
}
