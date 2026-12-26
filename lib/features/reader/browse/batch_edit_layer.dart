import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/confirm_dialog.dart';
import 'batch_edit_panel.dart';
import 'score_selection.dart';

/// The batch Edit details panel for the selected scores [ids], centered
/// over a list popover dimmed to [size]. A tap beside it closes it
/// ([onClose]), asking first when something was changed; Save applies the
/// edit to [ids] through [edits], then closes it.
List<Widget> batchEditLayer({
  required Size size,
  required Iterable<int> ids,
  required ScoreEdits edits,
  required VoidCallback onClose,
}) => [
  Positioned(
    left: 0,
    top: 0,
    width: size.width,
    height: size.height,
    child: _BatchEditScrim(ids: ids.toList(), edits: edits, onClose: onClose),
  ),
];

class _BatchEditScrim extends StatefulWidget {
  const _BatchEditScrim({
    required this.ids,
    required this.edits,
    required this.onClose,
  });

  final List<int> ids;
  final ScoreEdits edits;
  final VoidCallback onClose;

  @override
  State<_BatchEditScrim> createState() => _BatchEditScrimState();
}

class _BatchEditScrimState extends State<_BatchEditScrim> {
  /// Something in the panel was changed and not saved.
  bool _dirty = false;

  Future<void> _tapOutside() async {
    if (_dirty) {
      final l10n = context.l10n;
      final discard = await confirmDestructive(
        context,
        title: l10n.browseDiscardEditsTitle,
        body: l10n.browseDiscardEditsBody(widget.ids.length),
        action: l10n.browseDiscardEdits,
        cancel: l10n.browseKeepEditing,
      );
      if (!discard || !mounted) return;
    }
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final ids = widget.ids;
    final edits = widget.edits;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => unawaited(_tapOutside()),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: EncoreColors.scrim,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Center(
          child: GestureDetector(
            onTap: () {},
            child: BatchEditPanel(
              scores: [for (final id in ids) edits.of(scoreById(id))],
              edits: edits,
              onCancel: widget.onClose,
              onDirty: (d) => _dirty = d,
              onSave: (edit) {
                edits.apply(ids, edit);
                widget.onClose();
              },
            ),
          ),
        ),
      ),
    );
  }
}
