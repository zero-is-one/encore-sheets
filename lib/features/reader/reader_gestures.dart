import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import 'settings/app_prefs.dart';

/// Touches anywhere on the page that each run a [ReaderAction] of the
/// user's choosing (Settings › Gestures). Saved by name (`readerToJson`).
enum ReaderGesture {
  twoFingerTap(2),
  threeFingerTap(3),
  hold(1, holds: true),
  twoFingerHold(2, holds: true),
  threeFingerHold(3, holds: true);

  const ReaderGesture(this.fingers, {this.holds = false});

  final int fingers;

  /// The fingers stay down, rather than tap.
  final bool holds;

  /// The tap or hold made with [fingers]; null when there's none.
  static ReaderGesture? of(int fingers, {required bool holds}) {
    for (final g in values) {
      if (g.fingers == fingers && g.holds == holds) return g;
    }
    return null;
  }

  /// What each one does until it's changed; the rest do nothing.
  static const defaults = {
    twoFingerTap: ReaderAction.markup,
    hold: ReaderAction.display,
  };

  /// The ones that can do something while marking up ([MarkupAction]). No
  /// holds: fingers resting there are about to pan or zoom the page.
  static const whileMarkingUp = [twoFingerTap, threeFingerTap];

  IconData get icon => switch (this) {
    twoFingerTap || twoFingerHold => TablerIcons.hand_two_fingers,
    threeFingerTap || threeFingerHold => TablerIcons.hand_three_fingers,
    hold => TablerIcons.hand_click,
  };

  String label(AppLocalizations l10n) => switch (this) {
    twoFingerTap => l10n.guideTwoFingersTitle,
    threeFingerTap => l10n.gestureThreeFingerTap,
    hold => l10n.guideHoldTitle,
    twoFingerHold => l10n.gestureTwoFingerHold,
    threeFingerHold => l10n.gestureThreeFingerHold,
  };
}

/// What a tap with several fingers does while marking up.
enum MarkupAction {
  finish,
  undo,
  redo,
  penOrEraser;

  /// What each tap does until it's changed.
  static const defaults = {
    ReaderGesture.twoFingerTap: finish,
    ReaderGesture.threeFingerTap: undo,
  };

  String label(AppLocalizations l10n) => switch (this) {
    finish => l10n.markupActionFinish,
    undo => l10n.commonUndo,
    redo => l10n.commonRedo,
    penOrEraser => l10n.markupActionPenOrEraser,
  };
}
