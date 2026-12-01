import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../setlist_editor_model.dart';
import 'editor_field.dart';
import 'library_row.dart';

/// The library side of the editor: search by title or composer, and every
/// score with + to add it to the running order (or drag it there when
/// [draggable]).
class LibraryPane extends StatefulWidget {
  const LibraryPane({
    required this.model,
    this.draggable = true,
    this.onDone,
    super.key,
  });

  final SetlistEditorModel model;
  final bool draggable;

  /// Shows a Done button (the narrow layout's bottom sheet).
  final VoidCallback? onDone;

  @override
  State<LibraryPane> createState() => _LibraryPaneState();
}

class _LibraryPaneState extends State<LibraryPane> {
  final _search = TextEditingController();
  var _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Score> get _matches {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return Library.shared.visibleScores;
    return [
      for (final s in Library.shared.visibleScores)
        if (s.title.toLowerCase().contains(q) ||
            s.composer.toLowerCase().contains(q))
          s,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final matches = _matches;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.setlistLibraryHeading,
                  style: EncoreText.label(),
                ),
              ),
              if (widget.onDone != null)
                AmberButton(
                  label: l10n.commonDone,
                  height: 32,
                  radius: 10,
                  fontSize: 12.5,
                  onTap: widget.onDone,
                )
              else if (widget.draggable)
                Text(
                  l10n.setlistDragHint,
                  style: EncoreText.sans(
                    size: 11,
                    color: EncoreColors.white(0.35),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: EditorField(
            controller: _search,
            hint: l10n.setlistLibrarySearchHint,
            icon: TablerIcons.search,
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        Expanded(
          child: matches.isEmpty
              ? Center(
                  child: Text(
                    l10n.setlistNoMatches(_query),
                    style: EncoreText.sans(
                      size: 13,
                      color: EncoreColors.white(0.4),
                    ),
                  ),
                )
              : ListenableBuilder(
                  listenable: widget.model,
                  builder: (context, _) => ListView.builder(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                    itemCount: matches.length,
                    itemBuilder: (context, i) => LibraryRow(
                      score: matches[i],
                      added: widget.model.contains(matches[i].id),
                      draggable: widget.draggable,
                      onAdd: () => widget.model.add(matches[i].id),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

/// Opens [LibraryPane] in a dark bottom sheet (narrow layout).
Future<void> showLibrarySheet(BuildContext context, SetlistEditorModel model) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x99000000),
      builder: (context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: FrostedPanel(
          radius: 24,
          padding: EdgeInsets.zero,
          child: Material(
            color: Colors.transparent,
            child: LibraryPane(
              model: model,
              draggable: false,
              onDone: () => Navigator.of(context).pop(),
            ),
          ),
        ),
      ),
    );
