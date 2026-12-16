import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';

/// What an action's setting ([PageButton.value]) holds, so the editor
/// shows the right field. A [pitch] is a musical note ("A4"); [text] is
/// words to read (a written note, [ButtonAction.note]).
enum ActionValue { none, bpm, pitch, text, page, url, file, time, score, midi }

/// What an on-page button does when tapped while reading. Saved by
/// [name], so values are only ever added.
enum ButtonAction {
  metronome(TablerIcons.metronome),
  tempo(TablerIcons.metronome, ActionValue.bpm),
  pitch(TablerIcons.music, ActionValue.pitch),
  audio(TablerIcons.player_play),
  audioPause(TablerIcons.player_pause),
  audioResume(TablerIcons.player_play),
  audioFrom(TablerIcons.player_skip_forward, ActionValue.time),
  audioPlayer(TablerIcons.headphones),
  autoscroll(TablerIcons.arrow_autofit_down),
  page(TablerIcons.file, ActionValue.page),
  scoreStart(TablerIcons.chevrons_up),
  scoreEnd(TablerIcons.chevrons_down),
  halfForward(TablerIcons.arrow_bar_down),
  halfBack(TablerIcons.arrow_bar_up),
  pieceStart(TablerIcons.chevrons_up),
  pieceEnd(TablerIcons.chevrons_down),
  nextPiece(TablerIcons.player_track_next),
  previousPiece(TablerIcons.player_track_prev),
  openScore(TablerIcons.music_share, ActionValue.score),
  details(TablerIcons.info_circle),
  midi(TablerIcons.piano, ActionValue.midi),
  website(TablerIcons.world, ActionValue.url),
  file(TablerIcons.file_symlink, ActionValue.file),
  note(TablerIcons.note, ActionValue.text);

  const ButtonAction(this.icon, [this.value = ActionValue.none]);

  final IconData icon;

  /// The setting this action needs.
  final ActionValue value;

  /// It starts something, so its button can wait first
  /// ([PageButton.wait]). Moving, opening and pausing happen at once.
  bool get canWait => switch (this) {
    metronome || tempo || pitch => true,
    audio || audioResume || audioFrom => true,
    autoscroll || midi => true,
    _ => false,
  };

  /// [other] works the same thing (the metronome, the track), so using one
  /// button calls off another's wait to start it.
  bool worksWith(ButtonAction other) => _works == other._works;

  ButtonAction get _works => switch (this) {
    tempo => metronome,
    audioPause || audioResume || audioFrom => audio,
    _ => this,
  };

  String label(AppLocalizations l10n) => switch (this) {
    metronome => l10n.marksActionMetronome,
    tempo => l10n.marksActionTempo,
    pitch => l10n.marksActionPitch,
    audio => l10n.marksActionAudio,
    audioPause => l10n.marksActionAudioPause,
    audioResume => l10n.marksActionAudioResume,
    audioFrom => l10n.marksActionAudioFrom,
    audioPlayer => l10n.marksActionAudioPlayer,
    autoscroll => l10n.marksActionAutoscroll,
    page => l10n.marksActionPage,
    scoreStart => l10n.marksActionScoreStart,
    scoreEnd => l10n.marksActionScoreEnd,
    halfForward => l10n.marksActionHalfForward,
    halfBack => l10n.marksActionHalfBack,
    pieceStart => l10n.readerPieceStart,
    pieceEnd => l10n.readerPieceEnd,
    nextPiece => l10n.marksActionNextPiece,
    previousPiece => l10n.marksActionPreviousPiece,
    openScore => l10n.marksActionOpenScore,
    details => l10n.marksActionDetails,
    midi => l10n.marksActionMidi,
    website => l10n.marksActionWebsite,
    file => l10n.marksActionFile,
    note => l10n.marksActionNote,
  };
}

/// The Add page's groups of actions, so they aren't one flat grid. Every
/// action belongs to exactly one group.
enum ActionGroup {
  metronome(TablerIcons.metronome, [
    ButtonAction.metronome,
    ButtonAction.tempo,
    ButtonAction.pitch,
  ]),
  track(TablerIcons.headphones, [
    ButtonAction.audio,
    ButtonAction.audioPause,
    ButtonAction.audioResume,
    ButtonAction.audioFrom,
    ButtonAction.audioPlayer,
  ]),
  pages(TablerIcons.files, [
    ButtonAction.page,
    ButtonAction.scoreStart,
    ButtonAction.scoreEnd,
    ButtonAction.halfForward,
    ButtonAction.halfBack,
    ButtonAction.autoscroll,
  ]),
  setlist(TablerIcons.playlist, [
    ButtonAction.pieceStart,
    ButtonAction.pieceEnd,
    ButtonAction.nextPiece,
    ButtonAction.previousPiece,
  ]),
  open(TablerIcons.external_link, [
    ButtonAction.note,
    ButtonAction.openScore,
    ButtonAction.details,
    ButtonAction.website,
    ButtonAction.file,
    ButtonAction.midi,
  ]);

  const ActionGroup(this.icon, this.actions);

  final IconData icon;
  final List<ButtonAction> actions;

  static ActionGroup of(ButtonAction a) =>
      values.firstWhere((g) => g.actions.contains(a));

  String label(AppLocalizations l10n) => switch (this) {
    metronome => l10n.marksGroupMetronome,
    track => l10n.marksGroupTrack,
    pages => l10n.marksGroupPages,
    setlist => l10n.marksGroupSetlist,
    open => l10n.marksGroupOpen,
  };
}

/// How big an on-page button is drawn.
enum ButtonSize {
  small(0.8),
  medium(1),
  large(1.3);

  const ButtonSize(this.scale);
  final double scale;

  String label(AppLocalizations l10n) => switch (this) {
    small => l10n.marksSizeSmall,
    medium => l10n.marksSizeMedium,
    large => l10n.marksSizeLarge,
  };
}

/// What a button's wait ([PageButton.wait]) is counted in, and the longest
/// one. Saved by [name].
enum WaitUnit {
  seconds(60),
  bars(16);

  const WaitUnit(this.most);
  final int most;

  String label(AppLocalizations l10n) => switch (this) {
    seconds => l10n.marksWaitUnitSeconds,
    bars => l10n.marksWaitUnitBars,
  };
}

/// "1:05" or "65" as a duration (null when it reads as neither).
Duration? parseClock(String text) {
  final t = text.trim();
  if (t.isEmpty) return null;
  final parts = t.split(':');
  if (parts.length > 3) return null;
  var seconds = 0;
  for (final p in parts) {
    final n = int.tryParse(p);
    if (n == null || n < 0) return null;
    seconds = seconds * 60 + n;
  }
  return Duration(seconds: seconds);
}

/// An "open score" setting: the score's id and the 0-based page.
typedef ScoreAt = ({int id, int page});

/// Reads [ButtonAction.openScore]'s setting, "id:page" (page 1-based).
ScoreAt? parseScoreAt(String value) {
  final parts = value.split(':');
  final id = int.tryParse(parts.first);
  if (id == null) return null;
  final page = parts.length > 1 ? int.tryParse(parts[1]) ?? 1 : 1;
  return (id: id, page: (page - 1).clamp(0, 99999));
}

String formatScoreAt(int id, int page) => '$id:${page + 1}';
