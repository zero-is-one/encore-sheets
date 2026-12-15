import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/window_mode.dart';
import '../../library/library_actions.dart';
import 'row_menu.dart';
import 'setlist_running_order.dart';

/// A setlist row's ⋯ menu (also a long press on the row), a [RowMenu] with
/// the same items as a score's: Open from its first score, Open in
/// tab, Open in window, Edit details (the setlist editor), Add to setlist (its
/// scores, to another setlist), Move to folder and Libraries (each opens its
/// picker in the menu's place), Duplicate, Select multiple (Share is in the corner), then Delete.
///
/// [wide], where there is room, shows its running order on the left, to
/// look through. A score window, which only reads the library, keeps Open
/// and Share.
class SetlistRowMenu extends StatelessWidget {
  const SetlistRowMenu({
    required this.setlist,
    required this.onOpen,
    this.wide = false,
    this.onNewTab,
    this.onNewWindow,
    this.onEdit,
    this.onAddTo,
    this.onFolder,
    this.onShare,
    this.onDuplicate,
    this.onLibrary,
    this.onSelect,
    this.onDelete,
    super.key,
  });

  final Setlist setlist;
  final bool wide;
  final VoidCallback onOpen;
  final VoidCallback? onNewTab;
  final VoidCallback? onNewWindow;
  final VoidCallback? onEdit;
  final VoidCallback? onAddTo;
  final VoidCallback? onFolder;
  final VoidCallback? onShare;
  final VoidCallback? onDuplicate;

  /// No item while there is only one library.
  final VoidCallback? onLibrary;
  final VoidCallback? onSelect;
  final VoidCallback? onDelete;

  /// Whether [setlist] has a running order to show in the wide menu.
  static bool canBeWide(Setlist setlist) => setlist.availableEntries.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final one = Library.shared.hasOneLibrary;
    VoidCallback? edit(VoidCallback? f) => WindowMode.scoreWindow ? null : f;
    return RowMenu(
      title: setlist.name,
      detail: [
        l10n.setlistRowScoreCount(setlist.scoreIds.length),
        if (!one) setlistLibraryName(l10n, setlist.library),
      ].join(' · '),
      side: wide && canBeWide(setlist)
          ? SetlistRunningOrder(setlist: setlist)
          : null,
      actions: RowMenuActions(
        onOpen: onOpen,
        onOpenInNewTab: onNewTab,
        onOpenInNewWindow: onNewWindow,
        onEditDetails: edit(onEdit),
        onAddToSetlist: edit(onAddTo),
        onMoveToFolder: edit(onFolder),
        onShare: onShare,
        onDuplicate: edit(onDuplicate),
        onLibraries: one ? null : edit(onLibrary),
        libraries: setlistLibraryName(l10n, setlist.library),
        onSelectMultiple: edit(onSelect),
        onDelete: edit(onDelete),
      ),
    );
  }
}
