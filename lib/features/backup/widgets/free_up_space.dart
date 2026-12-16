import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/friendly_error.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/auto_backup.dart';
import '../../../core/storage/disk_space.dart';
import '../../../core/storage/save_trouble.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../reader/widgets/reader_dialogs.dart';
import '../backup_actions.dart';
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

typedef _Found = ({
  List<SavedBackup> all,
  List<SavedBackup> older,
  int? free,
  bool here,
});

/// What the app can free on a full device: its older automatic backups.
/// Shows how much the backups take, and deletes all the automatic ones but
/// the newest after asking. Backups made by hand are left alone.
class FreeUpSpace extends StatefulWidget {
  const FreeUpSpace({required this.onClose, super.key});

  final VoidCallback onClose;

  @override
  State<FreeUpSpace> createState() => _FreeUpSpaceState();
}

class _FreeUpSpaceState extends State<FreeUpSpace> {
  final _auto = AutoBackup.shared;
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
      final folder = (await _auto.folder()).path;
      final here = AppStorage.root?.path ?? folder;
      final found = (
        all: await _auto.list(),
        older: await _auto.older(),
        free: await DiskSpace.freeAt(here),
        here: DiskSpace.sameDrive(folder, here),
      );
      if (mounted) setState(() => _found = found);
    } on Object catch (e) {
      debugPrint('Could not list backups: $e');
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _delete(List<SavedBackup> older) async {
    setState(() {
      _asking = false;
      _deleting = true;
    });
    // Saving first: a backup that was due may take the room next.
    await _auto.delete(older, then: SaveTrouble.shared.retryNow);
    unawaited(SaveTrouble.shared.lookForRoom());
    await _look();
    if (mounted) setState(() => _deleting = false);
  }

  static int _bytes(List<SavedBackup> of) =>
      of.fold(0, (sum, b) => sum + b.bytes);

  @override
  Widget build(BuildContext context) => ReaderDialog(
    title: context.l10n.saveWarningFreeUp,
    width: 440,
    onClose: widget.onClose,
    children: [
      const SizedBox(height: 16),
      ...switch ((_found, _error)) {
        (final found?, _) => _body(context, found),
        (_, final e?) => [_text(friendlyError(context.l10n, e))],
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
            l10n.freeUpBackups(found.all.length, size(_bytes(found.all))),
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
            onConfirm: () => unawaited(_delete(older)),
            onCancel: () => setState(() => _asking = false),
          )
        else
          AmberButton(
            label: l10n.freeUpDelete(older.length, size(_bytes(older))),
            height: 44,
            radius: 12,
            expand: true,
            // Not while one is being made: it deletes older ones itself.
            onTap: _deleting || _auto.running
                ? null
                : () => setState(() => _asking = true),
          ),
        if (found.all.any((b) => !b.automatic)) ...[
          const SizedBox(height: 10),
          _text(l10n.freeUpManualKept, quiet: true),
        ],
      ],
    ];
  }
}
