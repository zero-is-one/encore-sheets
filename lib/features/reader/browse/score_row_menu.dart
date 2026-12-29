import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/window_mode.dart';
import '../../library/library_actions.dart';
import 'menu_page_preview.dart';
import 'row_menu.dart';

/// The line under or beside a score's title in its menu: who wrote it and
/// how many pages it has.
String scoreMenuDetail(AppLocalizations l10n, Score s) => [
  if (s.composer.isNotEmpty) s.composer,
  l10n.commonPageCount(s.pages),
].join(' · ');

/// A score row's ⋯ menu (also a long press on the row), a [RowMenu]: Open
/// from the start, Open in tab, Open in window, Edit details (the Metadata
/// popup), Add to setlist and Libraries (each opens its picker in the
/// menu's place), Duplicate, Select multiple (Share is in the corner), then Remove from
/// setlist (in a setlist) and Delete.
///
/// [wide], where there is room, shows the score's pages on the left
/// ([MenuPagePreview]), to look through: Open still starts on page 1.
/// The reader's title dropdown is one too, for the open score: no Open,
/// and with [below], [over] and [bare] (see [RowMenu]).
/// A score window, which only reads the library, keeps Open and Share.
class ScoreRowMenu extends StatefulWidget {
  const ScoreRowMenu({
    required this.score,
    this.onOpen,
    this.wide = false,
    this.onNewTab,
    this.onNewWindow,
    this.onEditMetadata,
    this.onAddTo,
    this.onShare,
    this.onDuplicate,
    this.onLibraries,
    this.onSelect,
    this.onRemove,
    this.onDelete,
    this.below,
    this.over,
    this.bare = false,
    super.key,
  });

  final Score score;
  final bool wide;
  final VoidCallback? onOpen;
  final VoidCallback? onNewTab;
  final VoidCallback? onNewWindow;
  final VoidCallback? onEditMetadata;
  final VoidCallback? onAddTo;
  final VoidCallback? onShare;
  final VoidCallback? onDuplicate;

  /// No item while there is only one library.
  final VoidCallback? onLibraries;
  final VoidCallback? onSelect;

  /// Takes the score out of the setlist the menu was opened in.
  final VoidCallback? onRemove;
  final VoidCallback? onDelete;
  final Widget? below;
  final Widget? over;
  final bool bare;

  @override
  State<ScoreRowMenu> createState() => _ScoreRowMenuState();
}

class _ScoreRowMenuState extends State<ScoreRowMenu> {
  /// The wide menu's page showing.
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final w = widget;
    final s = w.score;
    VoidCallback? edit(VoidCallback? f) => WindowMode.scoreWindow ? null : f;
    return RowMenu(
      title: s.title,
      detail: scoreMenuDetail(l10n, s),
      side: w.wide
          ? MenuPagePreview(
              score: s,
              page: _page,
              onPage: (p) => setState(() => _page = p),
            )
          : null,
      below: w.below,
      over: w.over,
      bare: w.bare,
      actions: RowMenuActions(
        onOpen: w.onOpen,
        onOpenInNewTab: w.onNewTab,
        onOpenInNewWindow: w.onNewWindow,
        onEditDetails: edit(w.onEditMetadata),
        onAddToSetlist: edit(w.onAddTo),
        onShare: w.onShare,
        onDuplicate: edit(w.onDuplicate),
        onLibraries: Library.shared.hasOneLibrary ? null : edit(w.onLibraries),
        libraries: libraryNames(l10n, s.libraries),
        onSelectMultiple: edit(w.onSelect),
        onRemoveFromSetlist: edit(w.onRemove),
        onDelete: edit(w.onDelete),
      ),
    );
  }
}
