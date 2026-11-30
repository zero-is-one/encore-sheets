import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/open_pill.dart';

/// Action bar pinned to the bottom of the Scores popover while scores are
/// selected: Edit details, Add to setlist, Share and Delete. Delete asks
/// first, in the bar itself; Share sends the scores' PDFs.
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

  /// The delete was confirmed.
  final VoidCallback onDelete;

  @override
  State<SelectBar> createState() => _SelectBarState();
}

class _SelectBarState extends State<SelectBar> {
  bool _confirming = false;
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
    final toast = _toast;
    final n = widget.count;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (toast != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FrostedPanel(
              radius: 12,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Text(toast, style: EncoreText.sans(size: 12.5)),
            ),
          ),
        FrostedPanel(
          radius: 14,
          padding: const EdgeInsets.all(6),
          borderColor: EncoreColors.white(0.14),
          child: SizedBox(
            height: 44,
            child: _confirming ? _confirm(n) : _actions(),
          ),
        ),
      ],
    );
  }

  Widget _actions() => Row(
    children: [
      Expanded(
        child: _Action(
          icon: TablerIcons.pencil,
          label: 'Edit details',
          onTap: widget.onEdit,
        ),
      ),
      Expanded(
        child: Builder(
          builder: (context) => _Action(
            icon: TablerIcons.playlist_add,
            label: 'Add to setlist',
            onTap: () => widget.onAddTo(rectOf(context)),
          ),
        ),
      ),
      Expanded(
        child: _Action(
          icon: TablerIcons.share,
          label: 'Share',
          onTap: () => widget.onShare == null
              ? _showToast("Sharing isn't available here")
              : widget.onShare!(),
        ),
      ),
      Expanded(
        child: _Action(
          icon: TablerIcons.trash,
          label: 'Delete',
          color: EncoreColors.rose,
          onTap: () => setState(() => _confirming = true),
        ),
      ),
    ],
  );

  Widget _confirm(int n) => Row(
    spacing: 8,
    children: [
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          'Move $n ${n == 1 ? 'score' : 'scores'} to Trash?',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: EncoreText.sans(size: 13.5, weight: FontWeight.w600),
        ),
      ),
      SoftButton(
        label: 'Cancel',
        height: 40,
        radius: 10,
        fontSize: 13,
        onTap: () => setState(() => _confirming = false),
      ),
      SizedBox(
        height: 40,
        child: Tap(
          radius: 10,
          color: EncoreColors.rose,
          onTap: () {
            setState(() => _confirming = false);
            widget.onDelete();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              child: Text(
                'Move to Trash',
                style: EncoreText.sans(
                  size: 13,
                  weight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

/// One of the bar's actions: icon and label.
class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? Colors.white;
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
                  size: 13,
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
