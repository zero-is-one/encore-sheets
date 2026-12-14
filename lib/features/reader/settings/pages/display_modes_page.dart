import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../display_modes.dart';
import '../../widgets/display_mode_line.dart';
import '../prefs_store.dart';
import '../settings_rows.dart';
import 'settings_controls.dart';

/// Saves the display modes after a change made in Settings, and shows it
/// in the readers open (and, from a score window, in the main app).
void displayModesEdited() {
  DisplayModes.changed.value++;
  PrefsStore.save();
  DisplayModes.relay?.call();
}

/// Settings › Display › Display modes: every mode in the order that
/// settles which one turns on (the first whose When matches). Drag a mode
/// by its handle to move it; tap it to edit it ([onOpen]).
class DisplayModesPage extends StatefulWidget {
  const DisplayModesPage({required this.onOpen, super.key});

  final ValueChanged<DisplayMode> onOpen;

  @override
  State<DisplayModesPage> createState() => _DisplayModesPageState();
}

class _DisplayModesPageState extends State<DisplayModesPage> {
  void _move(int from, int to) {
    final all = DisplayModes.all;
    setState(() => all.insert(to, all.removeAt(from)));
    displayModesEdited();
  }

  void _new(AppLocalizations l10n) {
    final from = DisplayModes.inUse ?? DisplayModes.all.first;
    final mode = DisplayModes.add(l10n.displayModeNewName, from);
    displayModesEdited();
    widget.onOpen(mode);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final all = DisplayModes.all;
    return ListenableBuilder(
      listenable: DisplayModes.changed,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsNote(l10n.displayModesNote),
          const SizedBox(height: 12),
          DecoratedBox(
            decoration: BoxDecoration(
              color: EncoreColors.fillFaint,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: EncoreColors.divider),
            ),
            child: ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorderItem: _move,
              children: [
                for (final (i, m) in all.indexed)
                  _ModeRow(
                    key: ValueKey(m.uid),
                    mode: m,
                    index: i,
                    onTap: () => widget.onOpen(m),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SettingsGroup(
            title: l10n.displayModesYours,
            rows: [
              SettingsRow(
                icon: TablerIcons.plus,
                label: l10n.displayModeNew,
                opens: true,
                onTap: () => _new(l10n),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One mode in the list: a drag handle, its name and When, In use when
/// it's the reader's mode now, and a chevron to its page.
class _ModeRow extends StatelessWidget {
  const _ModeRow({
    required this.mode,
    required this.index,
    required this.onTap,
    super.key,
  });

  final DisplayMode mode;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final inUse = identical(DisplayModes.inUse, mode);
    final pinned = DisplayModes.pinned == mode.uid;
    return Tap(
      onTap: onTap,
      radius: 14,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
        child: Row(
          children: [
            ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: AppIcon(
                  TablerIcons.grip_vertical,
                  size: 16,
                  color: EncoreColors.iconFaint,
                ),
              ),
            ),
            AppIcon(
              modeIcon(mode),
              size: 17,
              color: EncoreColors.textSecondary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    mode.title(l10n),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.body,
                      weight: FontWeight.w500,
                      color: EncoreColors.textPrimary,
                    ),
                  ),
                  Text(
                    pinned ? l10n.displayBecausePicked : mode.when.label(l10n),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.footnote,
                      color: EncoreColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            if (inUse)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  l10n.displayModeInUse,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    weight: FontWeight.w600,
                    color: EncoreColors.amber,
                  ),
                ),
              ),
            const SizedBox(width: 6),
            AppIcon(
              TablerIcons.chevron_right,
              size: 14,
              color: EncoreColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
