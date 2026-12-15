import '../../../core/l10n/l10n.dart';

/// What a stylus's side button, or a double-tap or squeeze of an Apple
/// Pencil, does (Settings › Stylus). Saved by [saved]; null is Nothing.
///
/// The side button is held while drawing, so it lends its tool to that
/// stroke only. A double-tap or squeeze happens off the page, so its tool
/// stays in hand (`StylusRun`).
enum StylusAction {
  /// What the iPad's own Apple Pencil settings say ([resolve]).
  ipadSetting,
  penOrEraser,
  showPens,
  eraser,
  firstFlatPen,
  lastFlatPen,
  undo,

  /// Back to the tool or pen used before. Only the iPad's settings ask
  /// for it.
  previousTool;

  /// The side button's choices: what makes sense for one stroke.
  static const forButton = [eraser, firstFlatPen, lastFlatPen, undo];

  /// The choices for a double-tap and a squeeze.
  static const forPencil = [ipadSetting, penOrEraser, showPens, ...forButton];

  /// Saved for a button or gesture that does nothing.
  static const nothing = 'Off';

  /// The name it's saved by ('FirstFlatPen').
  String get saved => '${name[0].toUpperCase()}${name.substring(1)}';

  /// The choice saved as [value], one of [from]; [or] when it's none of
  /// them.
  static StylusAction? read(
    Object? value,
    List<StylusAction> from,
    StylusAction? or,
  ) => value == nothing
      ? null
      : from.where((a) => a.saved == value).firstOrNull ?? or;

  String label(AppLocalizations l10n) => switch (this) {
    ipadSetting => l10n.settingsStylusIpadSetting(l10n.faceDoesNothing),
    penOrEraser => l10n.settingsStylusPenOrEraser,
    showPens => l10n.settingsStylusShowPens,
    eraser => l10n.settingsStylusButtonEraser,
    firstFlatPen => l10n.settingsStylusButtonFirstFlatPen,
    lastFlatPen => l10n.settingsStylusButtonLastFlatPen,
    undo => l10n.settingsStylusButtonUndo,
    previousTool => l10n.settingsStylusPreviousTool,
  };
}

/// The two gestures an Apple Pencil makes off the page.
enum PencilGesture {
  doubleTap(StylusAction.penOrEraser),
  squeeze(StylusAction.showPens);

  const PencilGesture(this.usual);

  /// What it does when the iPad doesn't say.
  final StylusAction usual;

  /// What the iPad's setting [preferred] asks for, in this app's terms:
  /// as `PencilGestures.swift` names it, or null when it isn't known.
  StylusAction? onIpad(String? preferred) => switch (preferred) {
    'eraser' => StylusAction.penOrEraser,
    'previous' => StylusAction.previousTool,
    'palette' => StylusAction.showPens,
    'ignore' || 'shortcut' => null,
    _ => usual,
  };

  /// What it does when [chosen] here and the iPad's setting is
  /// [preferred]. A shortcut the iPad runs for it always runs alone.
  StylusAction? resolve(StylusAction? chosen, String? preferred) {
    if (preferred == 'shortcut') return null;
    return chosen == StylusAction.ipadSetting ? onIpad(preferred) : chosen;
  }
}
