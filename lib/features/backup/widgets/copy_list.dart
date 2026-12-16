import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/relative_time.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../reader/settings/settings_rows.dart';
import '../backup_labels.dart';
import '../places/backup_texts.dart';
import '../places/copy_groups.dart';
import 'backup_rows.dart';

/// Copies of the library: the latest, the ones the user kept, and the
/// checkpoints. It scrolls in a box of its own, so however many there are
/// the card around it stays the same height, with what's under the list in
/// reach.
class CopyList extends StatefulWidget {
  const CopyList({
    required this.groups,
    required this.onOpen,
    this.showPlaces = true,
    super.key,
  });

  final List<CopyGroup> groups;
  final ValueChanged<CopyGroup> onOpen;

  /// Shows where each copy is.
  final bool showPlaces;

  /// The tallest it gets, and the part of the window it may take.
  static const _tallest = 380.0;
  static const _share = 0.45;

  @override
  State<CopyList> createState() => _CopyListState();
}

class _CopyListState extends State<CopyList> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  List<Widget> _rows(AppLocalizations l10n, CopyKind kind) => [
    for (final g in widget.groups)
      if (g.kind == kind)
        BackupRow(
          label: kind == CopyKind.latest
              ? l10n.backupLatest
              : backupTime(l10n, g.copy.made),
          note: _note(l10n, g),
          trailing: widget.showPlaces ? _Where(g) : null,
          onTap: () => widget.onOpen(g),
        ),
  ];

  static String _note(AppLocalizations l10n, CopyGroup g) {
    final scores = l10n.commonScoreCount(g.copy.scores);
    final line = g.kind == CopyKind.latest
        ? l10n.backupSavedAt(relativeTime(l10n, g.copy.made), scores)
        : scores;
    return g.ofThisDevice ? line : l10n.backupOfDevice(g.copy.deviceName, line);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final latest = _rows(l10n, CopyKind.latest);
    final kept = _rows(l10n, CopyKind.kept);
    final older = _rows(l10n, CopyKind.checkpoint);
    final tallest = MediaQuery.sizeOf(context).height * CopyList._share;
    return ConstrainedBox(
      key: const ValueKey('copy-list'),
      constraints: BoxConstraints(
        maxHeight: tallest < CopyList._tallest ? tallest : CopyList._tallest,
      ),
      child: Scrollbar(
        controller: _scroll,
        child: SingleChildScrollView(
          controller: _scroll,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (latest.isNotEmpty) BackupBox(rows: latest),
              if (kept.isNotEmpty)
                SettingsGroup(title: l10n.backupKeptByYou, rows: kept),
              if (older.isNotEmpty)
                SettingsGroup(title: l10n.backupCheckpoints, rows: older),
            ],
          ),
        ),
      ),
    );
  }
}

/// The icons of the places that hold a copy.
class _Where extends StatelessWidget {
  const _Where(this.group);

  final CopyGroup group;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Semantics(
      label: [for (final a in group.at) placeName(l10n, a.place)].join(', '),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          for (final a in group.at)
            AppIcon(
              placeIcon(a.place.where),
              size: 14,
              color: EncoreColors.textMuted,
            ),
        ],
      ),
    );
  }
}
