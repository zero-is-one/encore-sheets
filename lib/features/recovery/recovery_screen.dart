import 'dart:async';
import 'dart:io';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/error_log.dart';
import '../../core/known_problem.dart';
import '../../core/l10n/friendly_error.dart';
import '../../core/l10n/l10n.dart';
import '../../core/problem_report.dart';
import '../../core/storage/backup.dart';
import '../../core/storage/library_recovery.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../../core/widgets/encore_mark.dart';
import '../../core/widgets/encore_widgets.dart';
import '../backup/backup_actions.dart';
import '../backup/widgets/inline_confirm.dart';
import '../reader/settings/settings_rows.dart';
import '../report/report_dialog.dart';
import 'recovery_actions.dart';
import 'widgets/recovery_copy_list.dart';

/// Shown at launch when the library doesn't open: what happened, the
/// copies to go back to (newest first), and what else can be done. Once
/// the library is back it says what came back, then starts the app.
class RecoveryScreen extends StatefulWidget {
  const RecoveryScreen({
    required this.failure,
    required this.onOpened,
    super.key,
  });

  final LibraryFailure failure;
  final VoidCallback onOpened;

  @override
  State<RecoveryScreen> createState() => _RecoveryScreenState();
}

class _RecoveryScreenState extends State<RecoveryScreen> {
  late LibraryFailure _failure = widget.failure;
  int _pdfs = LibraryRecovery.pdfCount;

  /// Null until listed.
  List<RecoveryCopy>? _copies;

  /// What's being done, shown with a spinner over the screen.
  String? _busy;

  /// Why the last try didn't work.
  String? _problem;

  /// What a report is about: the last thing that failed, at first the
  /// library itself.
  ProblemReport? _last;

  ProblemReport _report() =>
      _last ?? ProblemReport.of('opening the library', _failure.error);

  bool _confirmRebuild = false;
  Recovered? _done;

  @override
  void initState() {
    super.initState();
    unawaited(_list());
  }

  Future<void> _list() async {
    List<RecoveryCopy> found;
    try {
      found = await LibraryRecovery.copies();
    } on Object catch (e, stack) {
      ErrorLog.record('listing copies', e, stack);
      found = const [];
    }
    if (mounted) setState(() => _copies = found);
  }

  /// Runs [work] with [label] over the screen; a failure is logged and
  /// told in plain words.
  Future<void> _run(String label, Future<void> Function() work) async {
    if (_busy != null) return;
    final l10n = context.l10n;
    setState(() {
      _busy = label;
      _problem = null;
      _confirmRebuild = false;
    });
    try {
      await work();
    } on Object catch (e, stack) {
      ErrorLog.record('recovery', e, stack);
      _last = ProblemReport.of('recovery', e, stack);
      _problem = e is DamagedCopy
          ? l10n.recoveryCopyDamaged
          : friendlyError(l10n, e);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _open({required bool anyway}) =>
      _run(context.l10n.recoveryOpening, () async {
        final failure = await LibraryRecovery.open(anyway: anyway);
        if (!mounted) return;
        if (failure == null) return widget.onOpened();
        _failure = failure;
        _pdfs = LibraryRecovery.pdfCount;
        _last = null;
        _problem = context.l10n.recoveryStillClosed;
      });

  Future<void> _restore(Future<File> Function() open, [RecoveryCopy? of]) {
    final l10n = context.l10n;
    return _run(l10n.backupRestoring, () async {
      _done = await LibraryRecovery.restore(
        await open(),
        nameFor: l10n.recoveryScoreName,
        of: of,
      );
    });
  }

  Future<void> _browse() async {
    final l10n = context.l10n;
    try {
      final f = await pickBackup();
      if (f != null && mounted) await _restore(() async => f);
    } on Object catch (e, stack) {
      ErrorLog.record('choosing a backup', e, stack);
      _last = ProblemReport.of('choosing a backup', e, stack);
      if (mounted) setState(() => _problem = friendlyError(l10n, e));
    }
  }

  Future<void> _rebuild() {
    final l10n = context.l10n;
    return _run(l10n.backupRestoring, () async {
      _done = await LibraryRecovery.rebuildFromPdfs(
        nameFor: l10n.recoveryScoreName,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: EncoreColors.night,
      body: Stack(
        children: [
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: _done == null
                        ? _choices(context.l10n)
                        : _result(context.l10n, _done!),
                  ),
                ),
              ),
            ),
          ),
          if (_busy case final label?) _overlay(label),
        ],
      ),
    );
  }

  Widget _heading(String title, String body) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const EncoreMark(size: 34, color: EncoreColors.amber),
      const SizedBox(height: 18),
      Semantics(
        header: true,
        child: Text(title, style: EncoreText.serif(size: TextSize.display)),
      ),
      const SizedBox(height: 10),
      Text(
        body,
        style: EncoreText.sans(
          size: TextSize.subhead,
          height: 1.5,
          color: EncoreColors.textSecondary,
        ),
      ),
    ],
  );

  List<Widget> _choices(AppLocalizations l10n) {
    final copies = _copies;
    final unreachable = _failure.trouble == LibraryTrouble.unreachable;
    return [
      _heading(
        unreachable ? l10n.recoveryUnreachableTitle : l10n.recoveryTitle,
        [
          switch (_failure.trouble) {
            LibraryTrouble.damaged => l10n.recoveryDamaged,
            LibraryTrouble.missing => l10n.recoveryMissing,
            LibraryTrouble.unreachable =>
              _failure.error is BackupTooNew
                  ? l10n.cloudRestoreTooNew
                  : l10n.recoveryUnreachable,
          },
          if (_pdfs > 0) l10n.recoveryPdfsHere(_pdfs),
          if (!unreachable) l10n.recoveryChoose,
        ].join(' '),
      ),
      if (_problem case final problem?) ...[
        const SizedBox(height: 14),
        Semantics(
          liveRegion: true,
          child: Text(
            problem,
            key: const ValueKey('recovery-problem'),
            style: EncoreText.sans(
              size: TextSize.body,
              color: EncoreColors.rose,
            ),
          ),
        ),
      ],
      if (unreachable) ...[
        const SizedBox(height: 18),
        AmberButton(
          label: l10n.commonRetry,
          icon: TablerIcons.refresh,
          expand: true,
          onTap: () => unawaited(_open(anyway: false)),
        ),
      ],
      if (copies != null)
        RecoveryCopyList(
          copies: copies,
          onOpen: (c) => unawaited(
            _restore(c.open, c).whenComplete(Backups.clearRecoveryZip),
          ),
          onBrowse: () => unawaited(_browse()),
        ),
      SettingsGroup(
        title: l10n.recoveryOtherHeader,
        rows: [
          if (_failure.canOpenAnyway)
            SettingsRow(
              icon: TablerIcons.book,
              label: l10n.recoveryOpenAnyway,
              onTap: () => unawaited(_open(anyway: true)),
            ),
          if (_pdfs > 0)
            if (_confirmRebuild)
              InlineConfirm(
                message: l10n.recoveryRebuildConfirm,
                confirmLabel: l10n.recoveryRebuildAction,
                onCancel: () => setState(() => _confirmRebuild = false),
                onConfirm: () => unawaited(_rebuild()),
              )
            else
              SettingsRow(
                icon: TablerIcons.files,
                label: l10n.recoveryRebuild,
                onTap: () => setState(() => _confirmRebuild = true),
              ),
          if (LibraryRecovery.hasDamagedFile)
            SettingsRow(
              icon: TablerIcons.download,
              label: l10n.recoverySaveDamaged,
              onTap: () => unawaited(
                _run(l10n.recoverySaving, () async {
                  await saveDamagedFile();
                }),
              ),
            ),
          SettingsRow(
            icon: TablerIcons.bug,
            label: l10n.reportOpen,
            onTap: () => unawaited(showReportDialog(context, _report())),
          ),
          SettingsRow(
            icon: TablerIcons.file_text,
            label: l10n.recoveryShareLog,
            onTap: () => unawaited(
              _run(
                l10n.recoverySaving,
                () => shareErrorLog(l10n.supportDiagnosticsSubject),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),
      Text(
        l10n.recoveryKept,
        style: EncoreText.sans(
          size: TextSize.footnote,
          height: 1.5,
          color: EncoreColors.textTertiary,
        ),
      ),
    ];
  }

  List<Widget> _result(AppLocalizations l10n, Recovered done) => [
    _heading(
      l10n.recoveryDoneTitle,
      [
        l10n.recoveryDoneScores(done.scores),
        if (done.fromPdfs > 0) l10n.recoveryDonePdfs(done.fromPdfs),
      ].join(' '),
    ),
    const SizedBox(height: 24),
    AmberButton(
      label: l10n.recoveryOpenLibrary,
      expand: true,
      onTap: widget.onOpened,
    ),
  ];

  Widget _overlay(String label) => Positioned.fill(
    child: AbsorbPointer(
      child: ColoredBox(
        color: EncoreColors.scrim,
        child: Center(
          child: Semantics(
            liveRegion: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(color: EncoreColors.amber),
                const SizedBox(height: 16),
                Text(label, style: EncoreText.sans(size: TextSize.subhead)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
