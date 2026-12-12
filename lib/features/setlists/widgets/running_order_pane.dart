import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../setlist_editor_model.dart';
import 'order_row.dart';
import 'placeholder_picker.dart';
import 'program_header.dart';

/// Takes row [key] out of [model]'s order, with a toast whose Undo puts it
/// back in its place.
void removeOrderRow(BuildContext context, SetlistEditorModel model, int key) {
  final undo = model.remove(key);
  showUndoToast(context, context.l10n.setlistPiecesRemoved(1), undo);
}

/// The running order: its piece count and length, the play order chips,
/// numbered rows reordered by their grips, a row to add a placeholder,
/// and drop targets for scores dragged in from the Scores list (dropped
/// on a placeholder, a score fills it). [onAddScores] shows an "Add
/// scores" button (narrow layout, where the list is a bottom sheet).
class RunningOrderPane extends StatelessWidget {
  const RunningOrderPane({
    required this.model,
    this.onAddScores,
    this.onSelect,
    super.key,
  });

  final SetlistEditorModel model;
  final VoidCallback? onAddScores;

  /// Called after a row is selected (the screen takes keyboard focus).
  final VoidCallback? onSelect;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: model,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 16, 8),
            child: SizedBox(
              height: 32,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.setlistRunningOrderHeading,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.label(),
                    ),
                  ),
                  Text(
                    [
                      context.l10n.setlistFooterPieceCount(model.pieces),
                      if (model.seconds case final s?)
                        context.l10n.setlistMinutes((s / 60).round()),
                    ].join(' · '),
                    style: EncoreText.sans(
                      size: TextSize.footnote,
                      weight: FontWeight.w500,
                      color: EncoreColors.textSecondary,
                    ),
                  ),
                  if (onAddScores != null) ...[
                    const SizedBox(width: 10),
                    SoftButton(
                      icon: TablerIcons.playlist_add,
                      label: context.l10n.setlistAddScores,
                      height: 32,
                      radius: 10,
                      fontSize: 12.5,
                      horizontal: 12,
                      onTap: onAddScores,
                    ),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 10),
            child: PlayOrderPicker(
              selected: model.playOrder,
              onSelect: model.applyOrder,
            ),
          ),
          Expanded(
            child: ReorderableListView.builder(
              buildDefaultDragHandles: false,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
              itemCount: model.entries.length,
              onReorderItem: model.reorder,
              proxyDecorator: (child, _, _) =>
                  Material(color: Colors.transparent, child: child),
              itemBuilder: (context, i) => KeyedSubtree(
                key: ValueKey(model.entries[i].key),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: _dropTarget(context, i),
                ),
              ),
              footer: _footer(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dropTarget(BuildContext context, int i) {
    final entry = model.entries[i];
    return DragTarget<int>(
      onAcceptWithDetails: (d) => entry.isPlaceholder
          ? model.fill(entry.key, d.data)
          : model.add(d.data, index: i),
      builder: (context, candidates, _) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (candidates.isNotEmpty && !entry.isPlaceholder)
            const DropIndicator(),
          OrderRow(
            entry: entry,
            index: i,
            selected: model.selectedKey == entry.key,
            onTap: () => _tapRow(context, entry),
            onRemove: () => removeOrderRow(context, model, entry.key),
          ),
        ],
      ),
    );
  }

  Future<void> _tapRow(BuildContext context, SetlistEntry entry) async {
    if (model.selectedKey != entry.key) model.select(entry.key);
    onSelect?.call();
    if (!entry.isPlaceholder) return;
    final id = await pickPlaceholderScore(context, note: entry.note);
    if (id != null) model.fill(entry.key, id);
  }

  /// "+ Add placeholder", which also takes drops at the end of the order.
  Widget _footer(BuildContext context) => DragTarget<int>(
    onAcceptWithDetails: (d) => model.add(d.data),
    builder: (context, candidates, _) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (candidates.isNotEmpty) const DropIndicator(),
        if (model.entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              onAddScores == null
                  ? context.l10n.setlistEmptyOrderDrag
                  : context.l10n.setlistEmptyOrder,
              textAlign: TextAlign.center,
              style: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.textMuted,
              ),
            ),
          ),
        SizedBox(
          height: 46,
          child: Tap(
            onTap: model.addPlaceholder,
            radius: 14,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 8,
              children: [
                AppIcon(
                  TablerIcons.plus,
                  size: 13,
                  color: EncoreColors.textTertiary,
                ),
                Text(
                  context.l10n.setlistAddPlaceholder,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    color: EncoreColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
