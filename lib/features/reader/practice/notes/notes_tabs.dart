import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import 'notes_tab.dart';

/// Notes while a setlist is played: a tab with the score's own notes, and
/// one with the setlist's ([setlistNotesTab] is the open one).
class NotesTabs extends StatelessWidget {
  const NotesTabs({
    required this.top,
    required this.score,
    required this.setlist,
    super.key,
  });

  static const _height = 44.0, _gap = 12.0;

  /// Distance from the top of the screen to the popover.
  final double top;

  /// Each tab's panel, told how far down the screen it starts.
  final Widget Function(double top) score;
  final Widget Function(double top) setlist;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: setlistNotesTab,
    builder: (context, onSetlist, _) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: _height,
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: EncoreColors.divider)),
          ),
          child: Row(
            children: [
              _Tab(
                icon: TablerIcons.music,
                label: context.l10n.notesTabScore,
                open: !onSetlist,
                onTap: () => setlistNotesTab.value = false,
              ),
              _Tab(
                icon: TablerIcons.playlist,
                color: EncoreColors.setlist,
                label: context.l10n.notesTabSetlist,
                open: onSetlist,
                onTap: () => setlistNotesTab.value = true,
              ),
            ],
          ),
        ),
        const SizedBox(height: _gap),
        Flexible(child: (onSetlist ? setlist : score)(top + _height + _gap)),
      ],
    ),
  );
}

/// One tab: white and underlined when open.
class _Tab extends StatelessWidget {
  const _Tab({
    required this.icon,
    required this.label,
    required this.open,
    required this.onTap,
    this.color,
  });

  final IconData icon;

  /// The icon's color; null for the label's.
  final Color? color;
  final String label;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = open ? EncoreColors.textPrimary : EncoreColors.textSecondary;
    return Flexible(
      child: Tap(
        onTap: onTap,
        radius: 8,
        selected: open,
        child: Container(
          height: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: open ? EncoreColors.here : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 7,
            children: [
              AppIcon(icon, size: 16, color: color ?? text),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    weight: open ? FontWeight.w600 : FontWeight.w500,
                    color: text,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
