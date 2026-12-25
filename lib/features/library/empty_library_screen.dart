import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/sample_data/sample_library.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../../core/widgets/app_toast.dart';
import '../backup/backup_actions.dart';
import '../backup/cloud/icloud_drive.dart';
import '../backup/places/backup_folder.dart';
import '../backup/places/backup_places.dart';
import '../backup/widgets/welcome_restore.dart';
import '../reader/open_reader.dart';
import '../reader/practice/metronome.dart';
import '../reader/reader_models.dart';
import '../reader/settings/pages/ask_passcode.dart';
import '../reader/settings/restrictions.dart';
import '../reader/widgets/import_popover.dart';
import '../reader/widgets/reader_dialogs.dart';
import '../reader/widgets/reader_top_bar.dart';
import '../report/problem_messages.dart';
import '../trash/trash_card.dart';
import 'widgets/spotlight.dart';
import 'widgets/welcome_choices.dart';

/// Shown while the library has no scores (first launch): start a new
/// library, or restore one. A new one begins at the reader's top bar with
/// the Import menu open and the rest dimmed; closing the menu with nothing
/// added comes back to the choice. Once a score is added the reader opens
/// on it. What was deleted can be recovered from the Trash.
class EmptyLibraryScreen extends StatefulWidget {
  const EmptyLibraryScreen({super.key});

  @override
  State<EmptyLibraryScreen> createState() => _EmptyLibraryScreenState();
}

enum _At { welcome, importing, restoring, trash }

class _EmptyLibraryScreenState extends State<EmptyLibraryScreen> {
  final _stack = GlobalKey();
  final _import = GlobalKey();
  final _metronome = Metronome();
  _At _at = _At.welcome;

  /// The Import menu was opened: it stays built once closed, as an import
  /// begun from it may still be running.
  bool _imported = false;

  /// The library is being replaced: nothing closes the restore.
  bool _busy = false;

  /// It's being replaced from a backup file.
  bool _fromFile = false;

  /// The Import button, in the screen's coordinates, once laid out.
  Rect? _target;

  static final BackupWhere _iCloud = (
    kind: PlaceKind.cloud,
    ref: ICloud.account.id,
  );

  /// The newest backup in the device's iCloud, once one is found.
  BackupCopy? _found;

  final _library = Library.shared;

  /// The scores in the Trash as this opened: one back from there (Undo)
  /// opens. Scores that come in otherwise (an import, sync) don't.
  late final _deleted = {for (final t in _library.trash) t.score.id};

  void _recovered() {
    if (!_deleted.any((id) => _library.liveScore(id) != null)) return;
    // Once all that comes back is back.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _at != _At.welcome) return;
      if (!(ModalRoute.of(context)?.isCurrent ?? false)) return;
      final score =
          _library.visibleScores
              .where((s) => _deleted.contains(s.id))
              .firstOrNull ??
          _deleted.map(_library.liveScore).nonNulls.firstOrNull;
      if (score != null) replaceReader(context, score);
    });
  }

  @override
  void initState() {
    super.initState();
    if (_deleted.isNotEmpty) _library.addListener(_recovered);
    Restrictions.shared.addListener(_locksChanged);
    if (ICloud.offered) unawaited(_lookInICloud());
  }

  Future<void> _lookInICloud() async {
    try {
      if (!await ICloud.signedIn()) return;
      final folder = await BackupPlaces.shared.openFolder(_iCloud);
      final found = (await folder.list()).firstOrNull;
      if (mounted && found != null) setState(() => _found = found);
    } on Object catch (e) {
      // Restore my library still looks there when asked.
      debugPrint('Could not look in iCloud: $e');
    }
  }

  @override
  void dispose() {
    _library.removeListener(_recovered);
    Restrictions.shared.removeListener(_locksChanged);
    _metronome.dispose();
    super.dispose();
  }

  /// New library: the Import menu, which Restrictions may lock.
  Future<void> _openImport() async {
    if (!await askPasscode(context, LockedTool.import) || !mounted) return;
    Restrictions.shared.open(LockedTool.import);
    setState(() {
      _at = _At.importing;
      _imported = true;
    });
  }

  /// Import locked again (the app was in the background): the menu and what
  /// it opened close, once the app is back in front.
  void _locksChanged() {
    if (!_lockedOpen) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_lockedOpen) return;
      final route = ModalRoute.of(context);
      if (route == null || !route.isActive) return;
      Navigator.of(context).popUntil((r) => identical(r, route));
      _dismissed();
    });
  }

  bool get _lockedOpen =>
      _at == _At.importing && Restrictions.shared.locksTool(LockedTool.import);

  /// Finds where the Import button is, after each layout.
  void _measure(Duration _) {
    if (!mounted) return;
    final button = _import.currentContext?.findRenderObject() as RenderBox?;
    final stack = _stack.currentContext?.findRenderObject() as RenderBox?;
    if (button == null || stack == null || !button.hasSize) return;
    final at = button.localToGlobal(Offset.zero, ancestor: stack);
    final rect = at & button.size;
    if (rect != _target) setState(() => _target = rect);
  }

  /// The menu, or the Trash, closed: if scores came in (several, or "Stay here"), open
  /// the reader on the newest.
  void _dismissed() {
    if (!mounted) return;
    setState(() => _at = _At.welcome);
    Restrictions.shared.close(LockedTool.import);
    final library = Library.shared;
    final first =
        library.visibleScores.firstOrNull ?? library.scores.firstOrNull;
    if (first != null) _open(first);
  }

  /// What opens once this screen is back in front ([_open]).
  VoidCallback? _onceBack;

  bool get _inFront => ModalRoute.isCurrentOf(context) ?? true;

  /// Opens [score] in this screen's place, once it's in front: another
  /// file's import may have opened over it meanwhile.
  void _open(Score score, {bool details = false}) {
    if (!mounted) return;
    if (_inFront) return replaceReader(context, score, details: details);
    _onceBack = () => _open(score, details: details);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_onceBack case final open? when _inFront) {
      _onceBack = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => open());
    }
  }

  /// Restores a backup file the user picks.
  Future<void> _restoreFile() async {
    final l10n = context.l10n;
    try {
      final file = await pickBackup();
      if (file == null || !mounted) return;
      setState(() => _busy = _fromFile = true);
      await restoreBackupFile(file);
      if (!mounted) return;
      showAppToast(context, l10n.backupRestored);
      await reloadAfterRestore(Navigator.of(context, rootNavigator: true));
    } on Object catch (e, stack) {
      if (!mounted) return;
      showProblemToast(
        appOverlay(context),
        'restoring a backup file',
        e,
        stack,
        l10n.backupRestoreFailed,
      );
    } finally {
      if (mounted) setState(() => _busy = _fromFile = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_at == _At.importing) {
      WidgetsBinding.instance.addPostFrameCallback(_measure);
    }
    final importing = _at == _At.importing;
    void welcome() => setState(() => _at = _At.welcome);
    return Scaffold(
      backgroundColor: EncoreColors.stage,
      body: Stack(
        key: _stack,
        fit: StackFit.expand,
        children: [
          if (!importing)
            WelcomeChoices(
              found: _found,
              onNew: () => unawaited(_openImport()),
              onRestore: () => setState(() => _at = _At.restoring),
              onTrash: () => setState(() => _at = _At.trash),
            ),
          if (_imported)
            Offstage(offstage: !importing, child: _importing(context)),
          if (_at == _At.trash)
            TrashCard(
              onClose: _dismissed,
              onToast: (text) => showAppToast(context, text),
              onOpen: (score) => replaceReader(context, score),
            ),
          if (_at == _At.restoring)
            ReaderDialog(
              title: context.l10n.cloudRestoreTitle,
              width: 500,
              onClose: _busy ? () {} : welcome,
              children: [
                if (_fromFile)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 48),
                    child: Column(
                      spacing: 16,
                      children: [
                        const CircularProgressIndicator(
                          color: EncoreColors.amber,
                        ),
                        Text(
                          context.l10n.backupRestoring,
                          style: EncoreText.sans(size: TextSize.subhead),
                        ),
                      ],
                    ),
                  )
                else
                  WelcomeRestore(
                    from: _found == null ? null : _iCloud,
                    onCancel: welcome,
                    onFile: () => unawaited(_restoreFile()),
                    onOpen: () => unawaited(
                      reloadAfterRestore(
                        Navigator.of(context, rootNavigator: true),
                      ),
                    ),
                    onBusy: (busy) => setState(() => _busy = busy),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  /// The reader's top bar with Import lit, and its menu.
  Widget _importing(BuildContext context) {
    final barBottom = MediaQuery.paddingOf(context).top + 56;
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: ReaderTopBar(
            score: null,
            setlist: null,
            openPop: ReaderPop.import,
            onPop: (_) {},
            onAnnotate: () {},
            metronome: _metronome,
            importKey: _import,
          ),
        ),
        if (_target case final target? when !ReaderTopBar.folds(context))
          CustomPaint(painter: SpotlightPainter(hole: target.inflate(6))),
        // Over the bar too: Import, like anywhere outside the menu, closes
        // it.
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _dismissed,
          ),
        ),
        PositionedDirectional(
          start: 12,
          top: barBottom + 8,
          child: ImportPopover(onDismiss: _dismissed, onOpen: _open),
        ),
      ],
    );
  }
}
