import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/device_id.dart';
import '../../../core/l10n/friendly_error.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/disk_space.dart';
import '../../../core/storage/save_trouble.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../reader/widgets/reader_dialogs.dart';
import '../../report/problem_messages.dart';
import '../backup_actions.dart';
import '../places/backup_folder.dart';
import '../places/backup_places.dart';
import '../places/library_restore.dart';
import '../places/place_drives.dart';
import 'inline_confirm.dart';

bool _open = false;

/// Opens [FreeUpSpace] over whatever is on screen (once).
Future<void> showFreeUpSpace(BuildContext context) async {
  if (_open) return;
  _open = true;
  try {
    await showDialog<void>(
      context: context,
      // The card brings its own.
      barrierColor: Colors.transparent,
      builder: (context) => Material(
        type: MaterialType.transparency,
        child: FreeUpSpace(onClose: () => Navigator.of(context).pop()),
      ),
    );
  } finally {
    _open = false;
  }
}

/// Where the backups on this device are.
BackupWhere deviceBackups(BackupPlaces places) =>
    places.places.where((p) => p.kind == PlaceKind.device).firstOrNull?.where ??
    (kind: PlaceKind.device, ref: '');

typedef _Found = ({
  List<BackupCopy> all,
  List<BackupCopy> older,
  int? free,
  bool here,
});

/// This device's own backups in [all] (newest first) from before its latest
/// one. A copy dated after [now] was made while the clock was ahead: it
/// isn't the latest, and is left alone.
@visibleForTesting
List<BackupCopy> olderBackups(List<BackupCopy> all, DateTime now) => [
  for (final c in all)
    if (!c.kept && c.deviceId == DeviceId.current && !c.made.isAfter(now)) c,
].skip(1).toList();

/// What the app can free on a full device: the checkpoints among the
/// backups kept on it. Shows how much the backups take, and deletes those
/// after asking. The latest copy, and ones the user kept, are left alone.
class FreeUpSpace extends StatefulWidget {
  const FreeUpSpace({required this.onClose, super.key});

  final VoidCallback onClose;

  @override
  State<FreeUpSpace> createState() => _FreeUpSpaceState();
}

class _FreeUpSpaceState extends State<FreeUpSpace> {
  final _places = BackupPlaces.shared;
  _Found? _found;
  Object? _error;
  bool _asking = false;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    unawaited(_look());
  }

  Future<void> _look() async {
    try {
      final where = deviceBackups(_places);
      final at = (await PlaceDrives.deviceFolder(where.ref)).path;
      final here = AppStorage.root?.path ?? at;
      final folder = await _places.openFolder(where);
      final all = await folder.list();
      final found = (
        all: all,
        // A restore may need what only an older one has.
        older: LibraryRestore.shared.reads(where)
            ? const <BackupCopy>[]
            : olderBackups(all, DateTime.now()),
        free: await DiskSpace.freeAt(here),
        here: DiskSpace.sameDrive(at, here),
      );
      if (mounted) setState(() => _found = found);
    } on Object catch (e) {
      debugPrint('Could not list backups: $e');
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _delete(_Found found) async {
    setState(() {
      _asking = false;
      _deleting = true;
    });
    try {
      await _places.hold(() async {
        final where = deviceBackups(_places);
        // A restore may have begun since.
        if (LibraryRestore.shared.reads(where)) return;
        // Listed again: a backup may have been made since.
        final folder = await _places.openFolder(where);
        await folder.remove(found.older);
      }, changed: false);
    } on Object catch (e) {
      debugPrint('Could not delete backups: $e');
    }
    await SaveTrouble.shared.retryNow();
    unawaited(SaveTrouble.shared.lookForRoom());
    await _look();
    if (mounted) setState(() => _deleting = false);
  }

  /// How much deleting the older ones gives back: what they alone hold.
  static int _spare(_Found found) =>
      BackupFolder.sizeOf(found.all) -
      BackupFolder.sizeOf([
        for (final c in found.all)
          if (!found.older.contains(c)) c,
      ]);

  @override
  Widget build(BuildContext context) => ReaderDialog(
    title: context.l10n.saveWarningFreeUp,
    width: 440,
    onClose: widget.onClose,
    children: [
      const SizedBox(height: 16),
      ...switch ((_found, _error)) {
        (final found?, _) => _body(context, found),
        (_, final e?) => [
          _text(friendlyError(context.l10n, e)),
          ReportLink('looking for space to free', e),
        ],
        _ => const [
          Center(child: CircularProgressIndicator(color: EncoreColors.amber)),
        ],
      },
    ],
  );

  Widget _text(String text, {bool quiet = false}) => Text(
    text,
    style: EncoreText.sans(
      size: quiet ? TextSize.footnote : TextSize.body,
      color: quiet ? EncoreColors.textTertiary : EncoreColors.textPrimary,
    ),
  );

  List<Widget> _body(BuildContext context, _Found found) {
    final l10n = context.l10n;
    String size(int bytes) => formatBytes(bytes, l10n.localeName);
    final older = found.older;
    final free = found.free;
    return [
      _text(
        [
          if (found.here)
            l10n.freeUpBackups(
              found.all.length,
              size(BackupFolder.sizeOf(found.all)),
            ),
          if (free != null) l10n.freeUpFree(size(free)),
        ].join(' '),
      ),
      const SizedBox(height: 16),
      if (!found.here)
        _text(l10n.freeUpOtherDrive, quiet: true)
      else if (older.isEmpty)
        _text(l10n.freeUpNothing, quiet: true)
      else ...[
        if (_asking)
          InlineConfirm(
            message: l10n.freeUpConfirm(older.length),
            confirmLabel: l10n.commonDelete,
            destructive: true,
            onConfirm: () => unawaited(_delete(found)),
            onCancel: () => setState(() => _asking = false),
          )
        else
          ListenableBuilder(
            listenable: _places,
            builder: (context, _) => AmberButton(
              label: l10n.freeUpDelete(older.length, size(_spare(found))),
              height: 44,
              radius: 12,
              expand: true,
              // Not while something is being saved: that deletes older ones
              // itself.
              onTap: _deleting || _places.running != null
                  ? null
                  : () => setState(() => _asking = true),
            ),
          ),
        if (found.all.any((c) => c.kept)) ...[
          const SizedBox(height: 10),
          _text(l10n.freeUpManualKept, quiet: true),
        ],
      ],
    ];
  }
}
