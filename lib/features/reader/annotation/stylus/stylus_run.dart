import '../../settings/stylus_actions.dart';
import '../annotation_session.dart';
import '../rail/tool_settings.dart';

/// What a double-tap or squeeze of the Apple Pencil does while marking up.
extension StylusRun on AnnotationSession {
  /// Runs [a]. With the pen manager open, any of them but Undo closes it
  /// first, and Show pens does only that.
  void run(StylusAction a) {
    if (a == StylusAction.undo) {
      undo();
      return;
    }
    if (penManagerOpen) {
      closePenManager();
      if (a == StylusAction.showPens) return;
    }
    closePopovers();
    switch (a) {
      case StylusAction.penOrEraser:
        switchEraser();
      case StylusAction.showPens:
        // The pen picked there is the one to draw with next.
        choose(AnnotationTool.pencil);
        openPenManager();
      case StylusAction.eraser:
        choose(AnnotationTool.eraser);
      case StylusAction.firstFlatPen:
        _hold(AnnotationSession.presets.indexWhere((p) => p.flat));
      case StylusAction.lastFlatPen:
        _hold(AnnotationSession.presets.lastIndexWhere((p) => p.flat));
      case StylusAction.previousTool:
        final (tool, pen) = before;
        if (tool == AnnotationTool.pencil) {
          _hold(AnnotationSession.presets.indexOf(pen));
        } else {
          choose(tool);
        }
      case StylusAction.undo || StylusAction.ipadSetting:
        break;
    }
  }

  /// Puts saved pen [i] in hand; with none (-1), the pen already there.
  void _hold(int i) {
    if (i >= 0) ToolSettings.shared.set(() => ToolSettings.shared.pen = i);
    choose(AnnotationTool.pencil);
  }
}
