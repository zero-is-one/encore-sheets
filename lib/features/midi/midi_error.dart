import '../../core/l10n/l10n.dart';

/// What went wrong in the MIDI hub, worded by the settings page.
enum MidiProblem { unavailable, connectFailed, bluetoothOff }

/// A [MidiProblem], with the device it concerns (for [connectFailed]).
class MidiError {
  const MidiError(this.problem, {this.device = ''});

  final MidiProblem problem;
  final String device;

  String message(AppLocalizations l10n) => switch (problem) {
    MidiProblem.unavailable => l10n.midiErrorUnavailable,
    MidiProblem.connectFailed => l10n.midiErrorConnectFailed(device),
    MidiProblem.bluetoothOff => l10n.midiErrorBluetoothOff,
  };
}
