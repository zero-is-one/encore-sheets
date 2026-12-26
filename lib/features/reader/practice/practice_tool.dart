import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/widgets/top_bar_icons.dart';

/// The practice tools, in rail order. The top bar's Practice button shows
/// the selected (or running) one's icon. [audio] is the score's tracks and
/// takes together: playing, recording and adding them; [notes] its stickies.
enum PracticeTool {
  metronome(TablerIcons.metronome, TopBarIcons.metronome),
  tuner(TablerIcons.gauge, TopBarIcons.tuner),
  tone(TablerIcons.wave_sine, TopBarIcons.tone),
  audio(TablerIcons.headphones, TopBarIcons.audio),
  notes(TablerIcons.note, TopBarIcons.notes);

  const PracticeTool(this.icon, this.barIcon);
  final IconData icon;

  /// [icon] as the top bar draws it (see [TopBarIcons]).
  final IconData barIcon;

  String label(AppLocalizations l10n) => switch (this) {
    metronome => l10n.practiceToolMetronome,
    tuner => l10n.practiceToolTuner,
    tone => l10n.practiceToolTone,
    audio => l10n.practiceToolAudio,
    notes => l10n.practiceToolNotes,
  };
}
