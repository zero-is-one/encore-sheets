import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/earlier_versions.dart';
import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../backup/places/backup_places.dart';
import '../../backup/widgets/free_up_space.dart';
import '../../reader/browse/delete_with_undo.dart';
import '../../reader/practice/audio_library.dart';
import '../../trash/trash.dart';
import '../storage_use.dart';
import 'storage_bar.dart';
import 'storage_parts.dart';

/// Settings › Storage: what the app takes on this device, as a total, a
/// bar split by kind and a row for each ([StorageKind]). Tapping a row
/// opens what's in it, with a way to make room.
class StoragePage extends StatefulWidget {
  const StoragePage({super.key});

  @override
  State<StoragePage> createState() => _StoragePageState();
}

class _StoragePageState extends State<StoragePage> {
  final _library = Library.shared;
  final _audio = AudioLibrary.shared;
  final _places = BackupPlaces.shared;

  StorageUse? _use;

  /// The tracks no score uses, largest first.
  List<LibraryAudio> _unused = const [];
  bool _failed = false;

  StorageKind? _open;
  bool _allTracks = false;

  /// Tracks are being deleted, or the cache cleared.
  bool _busy = false;

  bool _measuring = false;
  bool _again = false;
  Timer? _soon;

  /// How many scores or tracks are listed at first.
  static const _few = 5;

  /// What changes the sizes.
  late final _changes = Listenable.merge([
    _library,
    EarlierVersions.shared,
    _audio,
  ]);

  @override
  void initState() {
    super.initState();
    _changes.addListener(_changed);
    unawaited(_measure());
  }

  @override
  void dispose() {
    _changes.removeListener(_changed);
    _soon?.cancel();
    super.dispose();
  }

  /// Measures again once a burst of changes is over.
  void _changed() {
    _soon?.cancel();
    _soon = Timer(
      const Duration(milliseconds: 300),
      () => unawaited(_measure()),
    );
  }

  Future<void> _measure() async {
    if (_measuring) {
      _again = true;
      return;
    }
    _measuring = true;
    try {
      do {
        _again = false;
        final use = await StorageUse.measure();
        final unused = [...await _audio.unused()]
          ..sort((a, b) => _sizeOf(use, b).compareTo(_sizeOf(use, a)));
        if (!mounted) return;
        setState(() {
          _use = use;
          _unused = unused;
          _failed = false;
        });
      } while (_again);
    } on Object catch (e) {
      debugPrint('Could not measure the space used: $e');
      if (mounted) setState(() => _failed = true);
    } finally {
      _measuring = false;
    }
  }

  static int _sizeOf(StorageUse use, LibraryAudio a) => use.audio[a.file] ?? 0;

  Future<void> _deleteTracks(List<LibraryAudio> tracks) async {
    final l10n = context.l10n;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    setState(() => _busy = true);
    try {
      // Not while a backup reads the files.
      final deleted = await _places.hold(
        () => _audio.deleteUnused({for (final a in tracks) a.id}),
        changed: false,
      );
      if (deleted.count == 0) {
        if (overlay != null) showAppToastIn(overlay, l10n.storageTracksInUse);
        return;
      }
      if (overlay == null) return deleted.finish();
      showActionToastIn(
        overlay,
        l10n.storageTracksDeleted(deleted.count),
        action: l10n.commonUndo,
        onAction: deleted.undo,
      );
      // Once the toast has gone for sure.
      Timer(undoToastDuration + const Duration(seconds: 1), deleted.finish);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clearCache() async {
    setState(() => _busy = true);
    await StorageUse.clearCache();
    await _measure();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final use = _use;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_failed && use == null)
                  _line(
                    StorageNote(l10n.storageFailed),
                    StorageButton(
                      label: l10n.commonRetry,
                      onTap: () {
                        setState(() => _failed = false);
                        unawaited(_measure());
                      },
                    ),
                  )
                else
                  Row(
                    children: [
                      Expanded(child: StorageNote(l10n.storageTotal)),
                      const SizedBox(width: 8),
                      Text(
                        storageSize(l10n, use?.total),
                        style: EncoreText.sans(
                          size: TextSize.headline,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 10),
                StorageBar(use: use),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: EncoreColors.fill,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final k in StorageKind.values) ...[
                  if (k.index > 0)
                    Divider(height: 1, color: EncoreColors.divider),
                  StorageKindRow(
                    kind: k,
                    bytes: use?.of(k),
                    open: _open == k,
                    onTap: () => setState(() => _open = _open == k ? null : k),
                  ),
                  if (_open == k && use != null)
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        36,
                        0,
                        14,
                        14,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: _inside(l10n, k, use),
                      ),
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  /// [text] with [button] beside it, or under it where it's narrow.
  Widget _line(Widget text, Widget button) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 12,
    runSpacing: 8,
    children: [text, button],
  );

  /// What's in [kind], and the way to make room there.
  List<Widget> _inside(
    AppLocalizations l10n,
    StorageKind kind,
    StorageUse use,
  ) {
    switch (kind) {
      case StorageKind.scores:
        return _scores(l10n, use);
      case StorageKind.audio:
        return _tracks(l10n, use);
      case StorageKind.backups:
        return [
          _line(
            StorageNote(
              use.of(kind) == 0
                  ? l10n.freeUpBackups(0, '')
                  : l10n.storageBackupsAbout,
            ),
            StorageButton(
              label: l10n.saveWarningFreeUp,
              onTap: () => unawaited(
                showFreeUpSpace(context).then((_) {
                  if (mounted) unawaited(_measure());
                }),
              ),
            ),
          ),
        ];
      case StorageKind.trash:
        final items = Trash.shared.entries.length;
        return [
          _line(
            StorageNote(
              items == 0
                  ? l10n.trashIsEmpty
                  : l10n.storageTrashAbout(items, Trash.keepDays),
            ),
            StorageButton(
              label: l10n.trashOpen,
              onTap: () => Trash.openAsked.value++,
            ),
          ),
        ];
      case StorageKind.cache:
        return [
          _line(
            StorageNote(l10n.storageCacheAbout),
            StorageButton(
              label: l10n.commonClear,
              onTap: _busy || use.of(kind) == 0
                  ? null
                  : () => unawaited(_clearCache()),
            ),
          ),
        ];
    }
  }

  /// The scores whose PDFs take the most, each with a way to the Trash.
  List<Widget> _scores(AppLocalizations l10n, StorageUse use) {
    final byFile = <String, Score>{};
    for (final s in _library.scores) {
      // An item shows its parent's PDF: the parent is what takes the space.
      if (s.file case final f? when !s.isItem) byFile.putIfAbsent(f, () => s);
    }
    final largest = [
      for (final MapEntry(key: file, value: size) in use.scores.entries)
        if (byFile[file] case final s?) (score: s, size: size),
    ]..sort((a, b) => b.size.compareTo(a.size));
    return [
      StorageNote(l10n.storageScoresAbout),
      if (largest.isNotEmpty) ...[
        const SizedBox(height: 10),
        StorageNote(l10n.storageLargestScores, strong: true),
        for (final (:score, :size) in largest.take(_few))
          StorageItemRow(
            key: ValueKey(score.id),
            name: score.title,
            bytes: size,
            action: l10n.storageTrashScore(score.title),
            onRemove: () => trashScoresWithUndo(context, [score.id]),
          ),
      ],
    ];
  }

  /// How much tracks and takes are, and the tracks no score uses with
  /// Delete, for each and for all.
  List<Widget> _tracks(AppLocalizations l10n, StorageUse use) {
    // Each file once, whichever tracks share it.
    final files = {for (final a in _audio.items) ?a.file};
    final tracks = files.fold(0, (sum, f) => sum + (use.audio[f] ?? 0));
    final takes = use.of(StorageKind.audio) - tracks;
    final unused = _unused;
    final size = {for (final a in unused) ?a.file}
        .fold(0, (sum, f) => sum + (use.audio[f] ?? 0));
    final shown = _allTracks ? unused : unused.take(_few).toList();
    return [
      StorageNote(
        l10n.storageAudioAbout(
          storageSize(l10n, tracks),
          storageSize(l10n, takes),
        ),
      ),
      if (unused.isEmpty) ...[
        if (files.isNotEmpty) StorageNote(l10n.storageAudioAllUsed),
      ] else
        // A backup reads the files: they stay until it's done.
        ListenableBuilder(
          listenable: _places,
          builder: (context, _) {
            final free = !_busy && _places.running == null;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 10),
                _line(
                  StorageNote(
                    l10n.storageAudioUnused(
                      unused.length,
                      storageSize(l10n, size),
                    ),
                    strong: true,
                  ),
                  StorageButton(
                    label: l10n.storageDeleteThem(unused.length),
                    onTap: free ? () => unawaited(_deleteTracks(unused)) : null,
                  ),
                ),
                for (final a in shown)
                  StorageItemRow(
                    key: ValueKey(a.id),
                    name: a.name,
                    bytes: _sizeOf(use, a),
                    action: l10n.storageDeleteTrack(a.name),
                    onRemove: free ? () => unawaited(_deleteTracks([a])) : null,
                  ),
                if (shown.length < unused.length)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      onPressed: () => setState(() => _allTracks = true),
                      child: Text(
                        l10n.storageShowAll(unused.length),
                        style: EncoreText.sans(
                          size: TextSize.callout,
                          color: EncoreColors.amber,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
    ];
  }
}
