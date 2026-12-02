import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';

/// The practice tools, in rail order. The top bar's Practice button shows
/// the selected (or running) one's icon.
enum PracticeTool {
  metronome(TablerIcons.metronome),
  tuner(TablerIcons.gauge),
  tone(TablerIcons.wave_sine),
  record(TablerIcons.microphone),
  track(TablerIcons.headphones);

  const PracticeTool(this.icon);
  final IconData icon;

  String label(AppLocalizations l10n) => switch (this) {
    metronome => l10n.practiceToolMetronome,
    tuner => l10n.practiceToolTuner,
    tone => l10n.practiceToolTone,
    record => l10n.practiceToolRecord,
    track => l10n.practiceToolTrack,
  };
}
