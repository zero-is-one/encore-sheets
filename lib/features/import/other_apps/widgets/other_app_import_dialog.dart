import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../../backup/backup_actions.dart';
import '../../cloud/widgets/cloud_dialog.dart';
import '../other_app.dart';

/// Takes in [backup], another app's library: first what it holds, with
/// each part to bring in or leave out, then progress, then what was added.
/// Nothing is written before the user confirms.
///
/// For now a placeholder: the import runs on a timer and adds nothing.
// TODO(import-other-apps): pick the file, read it, run a real import job.
Future<void> showOtherAppImport(BuildContext context, OtherAppBackup backup) =>
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0x99000000),
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: FrostedPanel(
            padding: const EdgeInsets.all(16),
            child: OtherAppImportView(backup: backup),
          ),
        ),
      ),
    );

enum _Stage { review, importing, done }

class OtherAppImportView extends StatefulWidget {
  const OtherAppImportView({required this.backup, super.key});

  final OtherAppBackup backup;

  @override
  State<OtherAppImportView> createState() => _OtherAppImportViewState();
}

class _OtherAppImportViewState extends State<OtherAppImportView> {
  _Stage _stage = _Stage.review;
  late final Set<OtherAppPart> _chosen = {
    for (final p in widget.backup.parts)
      if (p.chosenByDefault) p,
  };
  Timer? _timer;
  int _done = 0;

  OtherAppBackup get _backup => widget.backup;
  int get _total =>
      _chosen.contains(OtherAppPart.scores) ? _backup.newScores : 0;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _toggle(OtherAppPart part) => setState(
    () => _chosen.contains(part) ? _chosen.remove(part) : _chosen.add(part),
  );

  void _start() {
    final step = (_total / 60).ceil().clamp(1, 1 << 30);
    setState(() => _stage = _Stage.importing);
    _timer = Timer.periodic(const Duration(milliseconds: 40), (t) {
      setState(() => _done = (_done + step).clamp(0, _total));
      if (_done < _total) return;
      t.cancel();
      setState(() => _stage = _Stage.done);
    });
  }

  void _close() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _stage != _Stage.importing,
    child: switch (_stage) {
      _Stage.review => _review(context),
      _Stage.importing => _importing(context),
      _Stage.done => _result(context),
    },
  );

  String _number(int n) =>
      NumberFormat.decimalPattern(context.l10n.localeName).format(n);

  Widget _review(BuildContext context) {
    final l10n = context.l10n;
    final app = _backup.app;
    final canImport = _chosen.isNotEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Row(
          spacing: 12,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: app.tint.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(8),
              ),
              child: SizedBox.square(
                dimension: 36,
                child: Center(
                  child: AppIcon(
                    TablerIcons.arrows_exchange,
                    size: 16,
                    color: app.tint,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.importShelfBackup(app.label(l10n)).toUpperCase(),
                    style: EncoreText.sans(
                      size: 10,
                      weight: FontWeight.w600,
                      color: EncoreColors.white(0.45),
                    ).copyWith(letterSpacing: 1.4),
                  ),
                  CloudDialogTitle(_backup.name),
                ],
              ),
            ),
          ],
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: EncoreColors.white(0.05),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              for (final p in _backup.parts)
                _PartRow(
                  label: p.label(l10n),
                  amount: p == OtherAppPart.audio
                      ? formatBytes(_backup.audioBytes, l10n.localeName)
                      : _number(_backup.count(p)),
                  chosen: _chosen.contains(p),
                  onTap: () => _toggle(p),
                ),
            ],
          ),
        ),
        if (_backup.duplicates > 0 && _chosen.contains(OtherAppPart.scores))
          Text(
            l10n.importOtherDuplicates(_backup.duplicates),
            style: EncoreText.sans(size: 12, color: EncoreColors.white(0.55)),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          spacing: 8,
          children: [
            SoftButton(
              label: l10n.commonCancel,
              height: 38,
              radius: 10,
              fontSize: 13,
              horizontal: 14,
              onTap: _close,
            ),
            AmberButton(
              label: _total > 0
                  ? l10n.importOtherImportScores(_total)
                  : l10n.importOtherImport,
              height: 38,
              radius: 10,
              fontSize: 13,
              horizontal: 16,
              onTap: canImport ? _start : null,
            ),
          ],
        ),
      ],
    );
  }

  Widget _importing(BuildContext context) {
    final l10n = context.l10n;
    final muted = EncoreText.sans(size: 12, color: EncoreColors.white(0.55));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.importOtherImporting,
                style: EncoreText.sans(size: 13.5, weight: FontWeight.w500),
              ),
            ),
            Text(
              l10n.importOtherProgress(_number(_done), _number(_total)),
              style: muted,
            ),
          ],
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: _total == 0 ? null : _done / _total,
            minHeight: 6,
            color: EncoreColors.amber,
            backgroundColor: EncoreColors.white(0.1),
          ),
        ),
        Text(l10n.importOtherKeepOpen, style: muted),
      ],
    );
  }

  Widget _result(BuildContext context) {
    final l10n = context.l10n;
    final setlists = _chosen.contains(OtherAppPart.setlists)
        ? _backup.count(OtherAppPart.setlists)
        : 0;
    final missing = _backup.missingFiles;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            const AppIcon(
              TablerIcons.circle_check,
              size: 22,
              color: EncoreColors.emerald,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    l10n.importOtherDone(_total, setlists),
                    style: EncoreText.sans(size: 14, weight: FontWeight.w600),
                  ),
                  if (missing > 0)
                    Text(
                      l10n.importOtherMissing(missing),
                      style: EncoreText.sans(
                        size: 12,
                        color: EncoreColors.white(0.55),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: AmberButton(
            label: l10n.importOtherShowLibrary,
            height: 38,
            radius: 10,
            fontSize: 13,
            horizontal: 16,
            onTap: _close,
          ),
        ),
      ],
    );
  }
}

/// One part of the backup with its checkbox and how much of it there is.
class _PartRow extends StatelessWidget {
  const _PartRow({
    required this.label,
    required this.amount,
    required this.chosen,
    required this.onTap,
  });

  final String label;
  final String amount;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: chosen,
    child: Tap(
      onTap: onTap,
      radius: 12,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            spacing: 10,
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: chosen ? EncoreColors.amber : null,
                  borderRadius: BorderRadius.circular(5),
                  border: chosen
                      ? null
                      : Border.all(color: EncoreColors.white(0.35), width: 1.5),
                ),
                child: chosen
                    ? const AppIcon(
                        TablerIcons.check,
                        size: 13,
                        color: EncoreColors.ink,
                      )
                    : null,
              ),
              Expanded(child: Text(label, style: EncoreText.sans(size: 13))),
              Text(
                amount,
                style: EncoreText.sans(
                  size: 12,
                  color: EncoreColors.white(0.55),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
