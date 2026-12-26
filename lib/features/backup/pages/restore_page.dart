import 'dart:async';
import 'dart:io';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/friendly_error.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import '../../../core/storage/backup_parts.dart';
import '../../../core/theme/encore_colors.dart';
import '../../reader/settings/settings_rows.dart';
import '../../report/problem_messages.dart';
import '../backup_actions.dart';
import '../backup_labels.dart';
import '../backup_nav.dart';
import '../places/backup_places.dart';
import '../places/backup_texts.dart';
import '../places/copy_groups.dart';
import '../places/copy_zip.dart';
import '../places/library_restore.dart';
import '../widgets/backup_hero.dart';
import '../widgets/backup_rows.dart';
import '../widgets/inline_confirm.dart';

/// The page that restores [group].
BackupStep restoreStep(BackupNav nav, CopyGroup group) => (
  title: (l10n) => group.kind == CopyKind.latest
      ? l10n.backupLatest
      : backupTime(l10n, group.copy.made),
  page: RestorePage(nav: nav, group: group),
);

/// The page that restores the backup file [file], which holds [parts] and
/// so many [scores] (null when it doesn't say).
BackupStep restoreFileStep(
  BackupNav nav,
  File file, {
  required Set<BackupPart> parts,
  required int? scores,
}) => (
  title: (_) => _nameOf(file),
  page: RestorePage(nav: nav, file: file, parts: parts, scores: scores),
);

String _nameOf(File f) => f.uri.pathSegments.last;

/// Restoring one copy of the library: what it holds, which place to take
/// it from, and whether it replaces this library or is added to it. A copy
/// the user kept can be deleted here.
class RestorePage extends StatefulWidget {
  const RestorePage({
    required this.nav,
    this.group,
    this.file,
    this.parts = const {},
    this.scores,
    super.key,
  }) : assert((group == null) != (file == null));

  final BackupNav nav;
  final CopyGroup? group;

  /// A backup file instead of a copy in a place, what it holds, and how
  /// many scores.
  final File? file;
  final Set<BackupPart> parts;
  final int? scores;

  @override
  State<RestorePage> createState() => _RestorePageState();
}

class _RestorePageState extends State<RestorePage> {
  late CopyAt? _from = widget.group?.nearest;
  bool _merge = false;
  bool _settings = true;
  bool _bindings = true;
  bool _asking = false;

  /// What's being done, in words; null when nothing is.
  String? _busy;

  /// How far it is, when that's known.
  double? _done;
  Object? _error;

  final _places = BackupPlaces.shared;

  @override
  void initState() {
    super.initState();
    if (widget.group != null) _places.choosing(on: true);
  }

  @override
  void dispose() {
    if (widget.group != null) _places.choosing(on: false);
    super.dispose();
  }

  Set<BackupPart> get _parts => _from?.copy.parts ?? widget.parts;

  /// Runs [work] with [label] in place of the page; whatever goes wrong is
  /// shown.
  Future<void> _run(String label, Future<void> Function() work) async {
    setState(() {
      _busy = label;
      _done = null;
      _error = null;
    });
    widget.nav.busy = true;
    try {
      await work();
    } on Object catch (e) {
      debugPrint('Could not restore: $e');
      if (e is BackupFileLost && widget.group != null && mounted) {
        // Another may have taken its place since the list was read: chosen
        // anew, from what's there now.
        final l10n = context.l10n;
        await widget.nav.finder.look();
        if (!mounted) return;
        widget.nav
          ..toast(restoreErrorText(l10n, e, _from?.place.where)!)
          ..pop();
        return;
      }
      if (mounted) setState(() => _error = e);
    } finally {
      widget.nav.busy = false;
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _replace() {
    final l10n = context.l10n;
    final nav = widget.nav;
    return _run(l10n.cloudRestoreStarting, () async {
      var spared = false;
      if (_from case (:final place, :final copy)?) {
        await LibraryRestore.shared.start(
          place.where,
          copy,
          settings: _settings,
          bindings: _bindings,
        );
        spared = LibraryRestore.shared.spared > 0;
      } else {
        await restoreBackupFile(
          widget.file!,
          settings: _settings,
          bindings: _bindings,
        );
      }
      // Its PDFs may still be on their way: the reader says so.
      nav.toast(spared ? l10n.backupRestoredKept : l10n.backupRestored);
      await nav.reload();
    });
  }

  Future<void> _add() {
    final nav = widget.nav;
    if (widget.file case final f?) {
      nav.merge(f, _nameOf(f));
      return Future.value();
    }
    final l10n = context.l10n;
    final (:place, :copy) = _from!;
    return _run(l10n.backupGetting, () async {
      final dir = await scratchFolder('merge');
      final zip = File('${dir.path}${Platform.pathSeparator}backup.zip');
      // With nothing being saved: that could replace the copy.
      await _places.hold(
        () async => zipCopy(
          await _places.openFolder(place.where),
          copy,
          zip,
          onProgress: (done) {
            if (mounted) setState(() => _done = done);
          },
        ),
        changed: false,
      );
      nav.merge(zip, backupTime(l10n, copy.made));
    });
  }

  Future<void> _delete() async {
    final l10n = context.l10n;
    final nav = widget.nav;
    setState(() => _asking = false);
    var failed = false;
    await _run(l10n.backupDeleteCopy, () async {
      for (final (:place, :copy) in widget.group!.at) {
        try {
          await _places.hold(() async {
            if (LibraryRestore.shared.reads(place.where)) {
              throw StateError('A restore still takes files from there');
            }
            // Opened with nothing being saved: it must know every copy.
            final folder = await _places.openFolder(place.where);
            await folder.remove([copy]);
          }, changed: false);
        } on Object catch (e) {
          debugPrint('Could not delete a copy: $e');
          failed = true;
        }
      }
    });
    nav.toast(failed ? l10n.backupCopyDeleteFailed : l10n.backupCopyDeleted);
    unawaited(nav.finder.look());
    if (mounted) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (_busy case final busy?) {
      return _done == null
          ? BackupWaiting(busy)
          : Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: BackupProgress(value: _done, text: busy),
            );
    }
    final group = widget.group;
    final canSettings = _parts.contains(BackupPart.settings);
    final canBindings = _parts.contains(BackupPart.bindings);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        if (_error case final e?) ...[
          BackupHero(
            icon: TablerIcons.alert_circle,
            color: EncoreColors.rose,
            title: l10n.cloudRestoreTitle,
            body:
                restoreErrorText(l10n, e, _from?.place.where) ??
                friendlyError(l10n, e),
          ),
          ReportLink('restoring a backup', e),
          const SizedBox(height: 12),
        ],
        _holds(l10n),
        if (group != null && group.at.length > 1)
          SettingsGroup(
            title: l10n.backupTakeFrom,
            rows: [
              for (final a in group.at)
                BackupRow(
                  icon: placeIcon(a.place.where),
                  label: placeName(l10n, a.place),
                  note: _about(l10n, group, a),
                  chosen: identical(a.copy, _from?.copy),
                  onTap: () => setState(() => _from = a),
                ),
            ],
          ),
        SettingsGroup(
          title: l10n.backupWhatHappens,
          rows: [
            BackupRow(
              label: l10n.backupReplace,
              note: l10n.backupReplaceNote,
              chosen: !_merge,
              onTap: () => setState(() => _merge = false),
            ),
            BackupRow(
              label: l10n.backupMerge,
              note: l10n.backupMergeNote,
              chosen: _merge,
              onTap: () => setState(() => _merge = true),
            ),
          ],
        ),
        if (!_merge && (canSettings || canBindings))
          BackupBox(
            rows: [
              if (canSettings)
                BackupRow(
                  icon: TablerIcons.settings,
                  label: l10n.backupRestoreAppSettings,
                  toggle: _settings,
                  onTap: () => setState(() => _settings = !_settings),
                ),
              if (canBindings)
                BackupRow(
                  icon: TablerIcons.keyboard,
                  label: l10n.backupRestoreBindings,
                  toggle: _bindings,
                  onTap: () => setState(() => _bindings = !_bindings),
                ),
            ],
          ),
        BackupButtons([
          if (_merge)
            amberButton(l10n.backupMergeGo, () => unawaited(_add()))
          else
            amberButton(l10n.cloudRestoreReplace, () => unawaited(_replace())),
        ]),
        if (group?.kind == CopyKind.kept)
          if (_asking)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: InlineConfirm(
                message: l10n.backupDeleteCopyAsk,
                confirmLabel: l10n.commonDelete,
                destructive: true,
                onConfirm: () => unawaited(_delete()),
                onCancel: () => setState(() => _asking = false),
              ),
            )
          else
            Center(
              child: BackupLink(
                l10n.backupDeleteCopy,
                () => setState(() => _asking = true),
              ),
            ),
      ],
    );
  }

  /// What the copy holds, beside what's here now.
  Widget _holds(AppLocalizations l10n) {
    final copy = _from?.copy;
    final scores = copy?.scores ?? widget.scores;
    if (scores == null) return const SizedBox.shrink();
    final count = l10n.commonScoreCount(scores);
    final missing = Library.shared.scores.length - scores;
    final device = widget.group?.ofThisDevice ?? true ? null : copy?.deviceName;
    return BackupHero(
      icon: TablerIcons.history,
      color: EncoreColors.textSecondary,
      title: copy == null
          ? count
          : l10n.backupScoresSetlists(
              count,
              l10n.cloudRestoreSetlists(copy.setlists),
            ),
      body: [
        ?device,
        // Another device's library says nothing of what was added here.
        if (device == null)
          missing > 0 ? l10n.backupBeforeLast(missing) : l10n.backupHasAll,
      ].join('\n'),
    );
  }

  /// What sets one place's copy apart from the others'.
  static String _about(AppLocalizations l10n, CopyGroup group, CopyAt a) => [
    if (a.place.kind == PlaceKind.device) l10n.backupNoDownload,
    copyLacks(l10n, a.copy),
    // Places are saved one after the other: one may be behind.
    if (group.copy.made.difference(a.copy.made) > const Duration(minutes: 10))
      backupTime(l10n, a.copy.made),
  ].where((s) => s.isNotEmpty).join(' · ');
}
