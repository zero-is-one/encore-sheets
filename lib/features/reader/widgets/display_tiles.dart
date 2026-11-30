import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../reader_models.dart';

/// The Display card's quick actions: Perform, Auto-scroll, Reflow and Half
/// page, as big tiles that light up amber when on. Below them, a hint or
/// link for whichever needs one.
class DisplayQuickTiles extends StatelessWidget {
  const DisplayQuickTiles({
    required this.options,
    required this.onChanged,
    required this.onAutoscroll,
    required this.onEditZones,
    super.key,
  });

  final DisplayOptions options;
  final VoidCallback onChanged;

  /// Starts or stops automatic scrolling.
  final VoidCallback onAutoscroll;

  /// Opens the reflow zone editor.
  final VoidCallback onEditZones;

  void _set(VoidCallback change) {
    change();
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final o = options;
    final hint = EncoreText.sans(size: 11.5, color: EncoreColors.white(0.45));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: 8,
          children: [
            _Tile(
              icon: TablerIcons.music,
              label: 'Perform',
              on: o.performing,
              onTap: () => _set(() => o.performing = !o.performing),
            ),
            _Tile(
              icon: o.scrolling
                  ? TablerIcons.player_stop
                  : TablerIcons.player_play,
              label: o.scrolling ? 'Stop scroll' : 'Auto-scroll',
              on: o.scrolling,
              onTap: onAutoscroll,
            ),
            _Tile(
              icon: TablerIcons.align_justified,
              label: 'Reflow',
              on: o.reflow,
              onTap: () => _set(() => o.reflow = !o.reflow),
            ),
            _Tile(
              icon: TablerIcons.separator_horizontal,
              label: 'Half page',
              on: o.halfPage,
              onTap: () => _set(() => o.halfPage = !o.halfPage),
            ),
          ],
        ),
        if (o.performing)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Only the edges, swipes and pedals turn pages. Hold two '
              'fingers on the page to unlock.',
              style: hint,
            ),
          ),
        if (o.halfPage)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Drag the amber tab on the page to set where it splits.',
              style: hint,
            ),
          ),
        if (o.reflow)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: onEditZones,
              child: Text(
                'Edit zones…',
                style: EncoreText.sans(size: 13, color: EncoreColors.amber),
              ),
            ),
          ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.label,
    required this.on,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = on ? EncoreColors.amber : EncoreColors.white(0.8);
    return Expanded(
      child: Semantics(
        button: true,
        toggled: on,
        child: Tap(
          onTap: onTap,
          radius: 14,
          color: on
              ? EncoreColors.amber.withValues(alpha: 0.16)
              : EncoreColors.white(0.06),
          border: Border.all(
            color: on
                ? EncoreColors.amber.withValues(alpha: 0.5)
                : Colors.transparent,
          ),
          child: SizedBox(
            height: 64,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppIcon(icon, size: 18, color: fg),
                const SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: 12,
                    weight: FontWeight.w500,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
