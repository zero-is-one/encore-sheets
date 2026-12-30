import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/library/earlier_versions.dart';
import '../../core/models/score.dart';
import '../../core/phone.dart';
import '../../core/storage/app_storage.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../../core/widgets/encore_widgets.dart';
import '../backup/widgets/inline_confirm.dart';
import '../reader/widgets/reader_dialogs.dart';
import 'trash.dart';
import 'widgets/earlier_version_row.dart';
import 'widgets/trash_entry_row.dart';

/// Tools › Trash: what the Trash is (on a phone one line, until More
/// unfolds it), then the deleted scores and setlists
/// with Recover and Delete ([TrashEntryRow]) and the scores as they were before a page change
/// ([EarlierVersionRow]), and Empty Trash (which asks first and erases
/// their files).
class TrashCard extends StatefulWidget {
  const TrashCard({
    required this.onClose,
    this.onToast,
    this.onOpen,
    super.key,
  });

  final VoidCallback onClose;
  final ValueChanged<String>? onToast;

  /// Opens a score made from an earlier version.
  final ValueChanged<Score>? onOpen;

  @override
  State<TrashCard> createState() => _TrashCardState();
}

class _TrashCardState extends State<TrashCard> {
  final _trash = Trash.shared;
  bool _confirmEmpty = false;

  /// A phone's short explanation was unfolded.
  bool _aboutOpen = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final muted = EncoreText.sans(
      size: TextSize.callout,
      color: EncoreColors.textTertiary,
    );
    return ListenableBuilder(
      listenable: _trash,
      builder: (context, _) => _card(l10n, muted, _trash.entries),
    );
  }

  Widget _card(AppLocalizations l10n, TextStyle muted, List<Object> entries) {
    // Rows keep their state (Delete asking) as others go.
    final places = {for (final (i, e) in entries.indexed) _keyOf(e): i};
    return ReaderDialog(
      eyebrow: l10n.trashEyebrow,
      title: l10n.trashTitle,
      width: 480,
      onClose: widget.onClose,
      slivers: [
        DecoratedSliver(
          decoration: BoxDecoration(
            color: EncoreColors.fill,
            borderRadius: BorderRadius.circular(14),
          ),
          sliver: entries.isEmpty
              ? SliverToBoxAdapter(
                  child: SizedBox(
                    height: 64,
                    child: Center(child: Text(l10n.trashIsEmpty, style: muted)),
                  ),
                )
              // Only the rows in view: a large delete puts hundreds here.
              : SliverList.builder(
                  itemCount: entries.length,
                  findChildIndexCallback: (key) => places[key],
                  itemBuilder: (_, i) => Column(
                    key: _keyOf(entries[i]),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (i > 0)
                        Divider(height: 1, color: EncoreColors.divider),
                      _row(l10n, entries[i]),
                    ],
                  ),
                ),
        ),
        if (entries.isNotEmpty && !_confirmEmpty)
          SliverToBoxAdapter(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: () => setState(() => _confirmEmpty = true),
                child: Text(
                  l10n.trashEmpty,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    color: EncoreColors.rose,
                  ),
                ),
              ),
            ),
          ),
      ],
      children: [
        const SizedBox(height: 12),
        if (PhoneScreen.either(context) && !_aboutOpen)
          _shortAbout(l10n)
        else ...[
          Text(
            l10n.trashAbout(Trash.keepDays),
            style: muted.copyWith(height: 1.45),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.trashVersionsIntro(EarlierVersions.maxPerScore),
            style: muted.copyWith(height: 1.45),
          ),
        ],
        const SizedBox(height: 16),
        if (_confirmEmpty)
          InlineConfirm(
            message: _emptyMessage(l10n),
            confirmLabel: l10n.trashEmpty,
            destructive: true,
            onCancel: () => setState(() => _confirmEmpty = false),
            onConfirm: () {
              _trash.empty();
              setState(() => _confirmEmpty = false);
              widget.onToast?.call(l10n.trashEmptied);
            },
          ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _shortAbout(AppLocalizations l10n) => Wrap(
    spacing: 6,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(
        l10n.trashAboutShort(Trash.keepDays),
        style: EncoreText.sans(
          size: TextSize.footnote,
          color: EncoreColors.textTertiary,
        ),
      ),
      Semantics(
        button: true,
        expanded: false,
        child: Tap(
          onTap: () => setState(() => _aboutOpen = true),
          radius: 6,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              l10n.commonMore,
              style: EncoreText.sans(
                size: TextSize.footnote,
                weight: FontWeight.w600,
                color: EncoreColors.amber,
              ),
            ),
          ),
        ),
      ),
    ],
  );

  static Key _keyOf(Object entry) => ValueKey(switch (entry) {
    final EarlierVersion v => v.id,
    final TrashItem t => ('score', t.score.id),
    final TrashSetlist t => ('setlist', t.setlist.id),
    _ => entry,
  });

  Widget _row(AppLocalizations l10n, Object entry) => switch (entry) {
    final EarlierVersion v => EarlierVersionRow(
      version: v,
      onToast: widget.onToast,
      onOpen: widget.onOpen,
    ),
    final TrashItem t => _deleted(l10n, t),
    final TrashSetlist t => _setlist(l10n, t),
    _ => const SizedBox.shrink(),
  };

  String _emptyMessage(AppLocalizations l10n) => switch ((
    _trash.items.length,
    _trash.setlists.length,
    _trash.versions.length,
  )) {
    (final scores, 0, 0) => l10n.trashEmptyConfirm(scores),
    (0, final lists, 0) => l10n.trashEmptyConfirmSetlists(lists),
    (0, 0, final versions) => l10n.trashEmptyConfirmVersions(versions),
    (final scores, final lists, 0) => l10n.trashEmptyConfirmScoresSetlists(
      scores,
      lists,
    ),
    (final scores, 0, final versions) => l10n.trashEmptyConfirmBoth(
      scores,
      versions,
    ),
    (0, final lists, final versions) => l10n.trashEmptyConfirmSetlistsVersions(
      lists,
      versions,
    ),
    (final scores, final lists, final versions) => l10n.trashEmptyConfirmAll(
      scores,
      lists,
      versions,
    ),
  };

  Widget _deleted(AppLocalizations l10n, TrashItem t) => TrashEntryRow(
    icon: TablerIcons.file_music,
    title: t.score.title,
    subtitle: l10n.trashItemSubtitle(
      t.score.composer,
      _when(l10n, t.daysAgo),
      t.daysLeft,
    ),
    about: t.score.composer,
    left: l10n.fileDaysLeft(t.daysLeft),
    bytes: () => _fileSize(t.score),
    onRecover: () {
      _trash.recover(t.score);
      widget.onToast?.call(l10n.trashRecovered(t.score.title));
    },
    onErase: () {
      _trash.erase(t.score);
      widget.onToast?.call(l10n.trashErased(t.score.title));
    },
  );

  Widget _setlist(AppLocalizations l10n, TrashSetlist t) => TrashEntryRow(
    icon: TablerIcons.playlist,
    title: t.setlist.name,
    subtitle: l10n.trashSetlistSubtitle(_when(l10n, t.daysAgo), t.daysLeft),
    about: l10n.shareTargetSetlist,
    left: l10n.fileDaysLeft(t.daysLeft),
    onRecover: () {
      _trash.recoverSetlist(t.setlist);
      widget.onToast?.call(l10n.trashRecovered(t.setlist.name));
    },
    onErase: () {
      _trash.eraseSetlist(t.setlist);
      widget.onToast?.call(l10n.trashErased(t.setlist.name));
    },
  );

  /// The size of [s]'s PDF, which erasing it frees (none for a piece of
  /// a songbook, which shows another score's).
  static int? _fileSize(Score s) {
    final path = s.file;
    if (path == null || path.startsWith('asset:') || !AppStorage.persistent) {
      return null;
    }
    final file = AppStorage.file(path);
    return file.existsSync() ? file.lengthSync() : null;
  }

  static String _when(AppLocalizations l10n, int days) => switch (days) {
    0 => l10n.trashDeletedToday,
    1 => l10n.trashDeletedYesterday,
    _ => l10n.trashDeletedDaysAgo(days),
  };
}
