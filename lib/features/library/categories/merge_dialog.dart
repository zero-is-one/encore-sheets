import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'field_data.dart';
import 'fields_window_parts.dart';
import 'merge_choice.dart';

/// Asks how to merge the names of [draft], or what to rename its only one
/// to. The draft as decided, or null if it was closed.
Future<MergeDraft?> askMerge(
  BuildContext context,
  FieldData data,
  MergeDraft draft,
) => showDialog<MergeDraft>(
  context: context,
  barrierColor: EncoreColors.scrim,
  builder: (_) => _MergeDialog(data: data, draft: draft),
);

class _MergeDialog extends StatefulWidget {
  const _MergeDialog({required this.data, required this.draft});

  final FieldData data;
  final MergeDraft draft;

  @override
  State<_MergeDialog> createState() => _MergeDialogState();
}

class _MergeDialogState extends State<_MergeDialog> {
  MergeDraft get _d => widget.draft;

  bool get _ready => _d.ready(widget.data.kind);

  /// Renaming to a name that's there already makes them one.
  bool get _merges =>
      !_d.renames ||
      (_ready && widget.data.count(_d.into(widget.data.kind)) > 0);

  void _done() {
    if (_ready) Navigator.of(context).pop(_d);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SmallWindow(
      title: _d.renames
          ? l10n.fieldsRenameTitle(_d.names.single)
          : l10n.fieldsMergeCount(_d.names.length),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!_d.renames)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        l10n.fieldsMergeHint,
                        style: EncoreText.sans(
                          size: TextSize.callout,
                          color: EncoreColors.textTertiary,
                        ),
                      ),
                    ),
                  MergeChoice(
                    data: widget.data,
                    draft: _d,
                    onChanged: () => setState(() {}),
                    onSubmit: _done,
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                SoftButton(
                  label: l10n.commonCancel,
                  height: 44,
                  radius: 12,
                  onTap: () => Navigator.of(context).pop(),
                ),
                AmberButton(
                  label: _merges ? l10n.categoriesMerge : l10n.commonRename,
                  height: 44,
                  radius: 12,
                  horizontal: 20,
                  onTap: _ready ? _done : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
