import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import 'batch_edit_panel.dart';
import 'score_selection.dart';

/// The batch Edit details panel for the selected scores [ids], centered
/// over a list popover dimmed to [size]. A tap beside it closes it
/// ([onClose]); Save applies the edit to [ids] through [edits], then
/// closes it.
List<Widget> batchEditLayer({
  required Size size,
  required Iterable<int> ids,
  required ScoreEdits edits,
  required VoidCallback onClose,
}) {
  final list = ids.toList();
  return [
    Positioned(
      left: 0,
      top: 0,
      width: size.width,
      height: size.height,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onClose,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0x99000000),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Center(
            child: GestureDetector(
              onTap: () {},
              child: BatchEditPanel(
                scores: [for (final id in list) edits.of(scoreById(id))],
                edits: edits,
                onCancel: onClose,
                onSave: (edit) {
                  edits.apply(list, edit);
                  onClose();
                },
              ),
            ),
          ),
        ),
      ),
    ),
  ];
}
