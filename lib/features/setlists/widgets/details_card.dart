import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/values/values_field.dart';
import '../setlist_editor_model.dart';
import 'editor_field.dart';

/// The setlist's label, folder and notes, in a card that opens under its
/// name. Folder suggests the folders the library's setlists already use. It
/// scrolls where it doesn't fit.
class DetailsCard extends StatefulWidget {
  const DetailsCard({required this.model, super.key});

  static const width = 400.0;

  final SetlistEditorModel model;

  @override
  State<DetailsCard> createState() => _DetailsCardState();
}

class _DetailsCardState extends State<DetailsCard> {
  late final _label = TextEditingController(text: widget.model.label);
  late final _notes = TextEditingController(text: widget.model.notes);

  @override
  void dispose() {
    _label.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final m = widget.model;
    return FrostedPanel(
      opacity: 1,
      padding: const EdgeInsets.all(16),
      child: Material(
        color: Colors.transparent,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              EditorField(
                controller: _label,
                hint: l10n.setlistLabelHint,
                icon: TablerIcons.tag,
                onChanged: (v) => m.update(() => m.label = v),
              ),
              _FolderField(
                folder: m.folder,
                onChanged: (v) => setState(() => m.update(() => m.folder = v)),
              ),
              EditorField(
                controller: _notes,
                hint: l10n.setlistNotesHint,
                icon: TablerIcons.notes,
                maxLines: 5,
                onChanged: (v) => m.update(() => m.notes = v),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The Folder field: a values field holding one folder, suggesting the
/// ones the library's setlists use (with how many each holds), in a box
/// like the editor's text fields.
class _FolderField extends StatelessWidget {
  const _FolderField({required this.folder, required this.onChanged});

  final String folder;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      constraints: const BoxConstraints(minHeight: 42),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 5, 6, 5),
      decoration: BoxDecoration(
        color: EncoreColors.fill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          AppIcon(TablerIcons.folder, size: 13, color: EncoreColors.textMuted),
          const SizedBox(width: 8),
          Expanded(
            child: ValuesField.list(
              label: l10n.setlistFolderHint,
              values: [if (folder.trim().isNotEmpty) folder.trim()],
              vocab: setlistFolders(
                Library.shared.visibleSetlists,
                kept: Library.shared.folderTree.folders,
              ),
              single: true,
              recentKey: 'setlistFolder',
              countLabel: l10n.setlistFolderCount,
              onChanged: (v) => onChanged(v.isEmpty ? '' : v.last),
            ),
          ),
        ],
      ),
    );
  }
}
