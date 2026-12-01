import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../setlist_editor_model.dart';
import 'editor_field.dart';

const _orderIcons = {
  PlayOrder.manual: TablerIcons.hand_click,
  PlayOrder.title: TablerIcons.sort_ascending_letters,
  PlayOrder.leastRecent: TablerIcons.clock,
  PlayOrder.shuffle: TablerIcons.arrows_shuffle,
};

/// The setlist's program: label, folder, notes and play order. [wide] puts
/// the fields side by side; otherwise they stack.
class ProgramHeader extends StatefulWidget {
  const ProgramHeader({required this.model, required this.wide, super.key});

  final SetlistEditorModel model;
  final bool wide;

  @override
  State<ProgramHeader> createState() => _ProgramHeaderState();
}

class _ProgramHeaderState extends State<ProgramHeader> {
  late final _label = TextEditingController(text: widget.model.label);
  late final _folder = TextEditingController(text: widget.model.folder);
  late final _notes = TextEditingController(text: widget.model.notes);

  @override
  void dispose() {
    _label.dispose();
    _folder.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final m = widget.model;
    final label = EditorField(
      controller: _label,
      hint: l10n.setlistLabelHint,
      icon: TablerIcons.tag,
      onChanged: (v) => m.label = v,
    );
    final folder = EditorField(
      controller: _folder,
      hint: l10n.setlistFolderHint,
      icon: TablerIcons.folder,
      onChanged: (v) => m.folder = v,
    );
    final notes = EditorField(
      controller: _notes,
      hint: l10n.setlistNotesHint,
      icon: TablerIcons.notes,
      maxLines: 3,
      onChanged: (v) => m.notes = v,
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
      decoration: BoxDecoration(
        color: EncoreColors.ink,
        border: Border(bottom: BorderSide(color: EncoreColors.white(0.06))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          if (widget.wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                Expanded(flex: 2, child: label),
                Expanded(flex: 2, child: folder),
                Expanded(flex: 4, child: notes),
              ],
            )
          else ...[
            Row(
              spacing: 10,
              children: [
                Expanded(child: label),
                Expanded(child: folder),
              ],
            ),
            notes,
          ],
          ListenableBuilder(
            listenable: m,
            builder: (context, _) =>
                PlayOrderPicker(selected: m.playOrder, onSelect: m.applyOrder),
          ),
        ],
      ),
    );
  }
}

/// "Play order" chips: Manual / Title / Least recently played / Shuffle.
class PlayOrderPicker extends StatelessWidget {
  const PlayOrderPicker({
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final PlayOrder selected;
  final ValueChanged<PlayOrder> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: 6,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              l10n.setlistPlayOrderHeading,
              style: EncoreText.label(),
            ),
          ),
          for (final o in PlayOrder.values) _chip(l10n, o),
        ],
      ),
    );
  }

  Widget _chip(AppLocalizations l10n, PlayOrder o) {
    final on = o == selected;
    final fg = on ? EncoreColors.ink : EncoreColors.white(0.75);
    return SizedBox(
      height: 32,
      child: Tap(
        onTap: () => onSelect(o),
        radius: 16,
        color: on ? EncoreColors.amber : EncoreColors.white(0.06),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              AppIcon(_orderIcons[o]!, size: 12, color: fg),
              Text(
                o.label(l10n),
                style: EncoreText.sans(
                  size: 12,
                  weight: on ? FontWeight.w600 : FontWeight.w400,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
