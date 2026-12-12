import 'package:material_ui/material_ui.dart';

import '../motion.dart';
import '../theme/encore_colors.dart';
import 'focus_ring.dart';

/// On/off toggle: an amber track with a white knob when on.
///
/// Screen readers hear a switch that's on or off; Tab reaches it (showing
/// the [FocusRing]) and Enter or Space flips it. With no [onTap] it's
/// disabled: dimmed, and taps and keys do nothing.
///
/// When a whole row already toggles it (a settings row), set
/// [standalone] false: the row then owns focus and semantics, and the
/// switch is only its picture.
class EncoreSwitch extends StatelessWidget {
  const EncoreSwitch({
    required this.value,
    required this.onTap,
    this.label,
    this.standalone = true,
    super.key,
  });

  final bool value;
  final VoidCallback? onTap;

  /// What it switches, for screen readers when no text sits beside it.
  final String? label;

  /// False when a surrounding row handles focus, keys and semantics.
  final bool standalone;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final track = AnimatedContainer(
      duration: motion(context, const Duration(milliseconds: 150)),
      width: 44,
      height: 24,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: value ? EncoreColors.amber : EncoreColors.fillStrong,
        borderRadius: BorderRadius.circular(12),
      ),
      child: AnimatedAlign(
        duration: motion(context, const Duration(milliseconds: 150)),
        alignment: value
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: Container(
          width: 20,
          height: 20,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
    final look = enabled ? track : Opacity(opacity: 0.4, child: track);
    if (!standalone) {
      return ExcludeFocus(child: ExcludeSemantics(child: look));
    }
    return FocusRing(
      radius: 12,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              onTap?.call();
              return null;
            },
          ),
        },
        child: Semantics(
          toggled: value,
          enabled: enabled,
          label: label,
          onTap: onTap,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            excludeFromSemantics: true,
            child: look,
          ),
        ),
      ),
    );
  }
}
