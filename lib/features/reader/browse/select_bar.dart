import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/open_pill.dart';

/// Action bar pinned to the bottom of the Scores popover while scores are
/// selected: how many ("3 selected"), then Edit details, Add to setlist,
/// Share and Delete. Delete moves
/// them to the Trash at once, with an Undo toast; Share sends the PDFs.
class SelectBar extends StatefulWidget {
  const SelectBar({
    required this.count,
    required this.onEdit,
    required this.onAddTo,
    required this.onDelete,
    this.onShare,
    super.key,
  });

  /// Shares the selected scores' PDFs.
  final VoidCallback? onShare;

  /// How many scores are selected.
  final int count;
  final VoidCallback onEdit;

  /// Gets the Add to setlist button's screen rect, to anchor the picker.
  final ValueChanged<Rect> onAddTo;

  /// Delete was tapped.
  final VoidCallback onDelete;

  @override
  State<SelectBar> createState() => _SelectBarState();
}

class _SelectBarState extends State<SelectBar> {
  String? _toast;
  Timer? _toastTimer;

  @override
  void dispose() {
    _toastTimer?.cancel();
    super.dispose();
  }

  void _showToast(String message) {
    _toastTimer?.cancel();
    setState(() => _toast = message);
    _toastTimer = Timer(
      const Duration(seconds: 2),
      () => mounted ? setState(() => _toast = null) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final toast = _toast;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (toast != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FrostedPanel(
              radius: 12,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Text(
                toast,
                style: EncoreText.sans(size: TextSize.footnote),
              ),
            ),
          ),
        FrostedPanel(
          radius: 14,
          padding: const EdgeInsets.all(6),
          borderColor: EncoreColors.border,
          child: SizedBox(height: 44, child: _actions(l10n)),
        ),
      ],
    );
  }

  Widget _actions(AppLocalizations l10n) => Row(
    children: [
      Padding(
        padding: const EdgeInsetsDirectional.only(start: 10, end: 4),
        child: Text(
          l10n.browseSelectedCount(widget.count),
          style: EncoreText.sans(
            size: TextSize.callout,
            weight: FontWeight.w600,
            color: EncoreColors.amber,
          ),
        ),
      ),
      Expanded(
        child: SelectBarAction(
          icon: TablerIcons.pencil,
          label: l10n.browseEditDetails,
          onTap: widget.onEdit,
        ),
      ),
      Expanded(
        child: Builder(
          builder: (context) => SelectBarAction(
            icon: TablerIcons.playlist_add,
            label: l10n.setlistAddTo,
            onTap: () => widget.onAddTo(rectOf(context)),
          ),
        ),
      ),
      Expanded(
        child: SelectBarAction(
          icon: TablerIcons.share,
          label: l10n.commonShare,
          onTap: () => widget.onShare == null
              ? _showToast(l10n.browseSharingUnavailable)
              : widget.onShare!(),
        ),
      ),
      Expanded(
        child: SelectBarAction(
          icon: TablerIcons.trash,
          label: l10n.commonDelete,
          color: EncoreColors.rose,
          onTap: widget.onDelete,
        ),
      ),
    ],
  );
}

/// One of a select bar's actions: icon and label.
class SelectBarAction extends StatelessWidget {
  const SelectBarAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    super.key,
  });

  final IconData icon;
  final String label;

  /// Null disables the action: gray ([EncoreColors.disabledText]), inert.
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = onTap == null
        ? EncoreColors.disabledText
        : color ?? Colors.white;
    return Tap(
      onTap: onTap,
      radius: 10,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            AppIcon(icon, size: 14, color: fg),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: TextSize.callout,
                  weight: FontWeight.w500,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
