import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../face_gesture.dart';
import '../face_settings.dart';

/// All eleven gestures, each with what it does ("Not used" when nothing).
/// Dimmed and not selectable while [enabled] is false. In one column the
/// [selected] row shows [expandedChild] under it.
class FaceGestureList extends StatelessWidget {
  const FaceGestureList({
    required this.settings,
    required this.selected,
    required this.enabled,
    required this.onSelect,
    this.expandedChild,
    super.key,
  });

  final FaceSettings settings;
  final FaceGesture? selected;
  final bool enabled;
  final ValueChanged<FaceGesture> onSelect;
  final Widget? expandedChild;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: IgnorePointer(
        ignoring: !enabled,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final g in FaceGesture.values) ...[
                _Row(
                  gesture: g,
                  action: settings[g].action?.label(l10n),
                  selected: g == selected,
                  onTap: () => onSelect(g),
                ),
                if (g == selected && expandedChild != null) expandedChild!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.gesture,
    required this.action,
    required this.selected,
    required this.onTap,
  });

  final FaceGesture gesture;
  final String? action;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Semantics(
      selected: selected,
      button: true,
      child: Tap(
        onTap: onTap,
        radius: 12,
        color: selected ? EncoreColors.white(0.06) : Colors.transparent,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: selected
              ? const BoxDecoration(
                  border: BorderDirectional(
                    start: BorderSide(color: EncoreColors.amber, width: 3),
                  ),
                )
              : null,
          child: Row(
            spacing: 12,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: EncoreColors.white(0.06),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: AppIcon(
                    gesture.icon,
                    size: 16,
                    color: EncoreColors.white(0.8),
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  gesture.label(l10n),
                  style: EncoreText.sans(size: 14, weight: FontWeight.w500),
                ),
              ),
              Flexible(child: _Chip(text: action ?? l10n.faceNotUsed, on: action != null)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.on});

  final String text;
  final bool on;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: on
          ? EncoreColors.amber.withValues(alpha: 0.16)
          : EncoreColors.white(0.06),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: EncoreText.sans(
        size: 12,
        weight: FontWeight.w500,
        color: on ? EncoreColors.amber : EncoreColors.white(0.45),
      ),
    ),
  );
}
