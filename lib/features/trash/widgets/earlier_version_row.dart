import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/earlier_versions.dart';
import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../backup/widgets/inline_confirm.dart';
import '../../pages/page_editor_actions.dart';
import '../../report/problem_messages.dart';
import '../earlier_version_actions.dart';

/// What an [EarlierVersionRow] is asking about.
enum _Asking { restore, delete }

/// A score in the Trash as it was before its pages were changed: Restore
/// puts it back (asking first), Open as a separate score makes a new one,
/// Delete erases it (asking first).
class EarlierVersionRow extends StatefulWidget {
  const EarlierVersionRow({
    required this.version,
    this.onToast,
    this.onOpen,
    super.key,
  });

  final EarlierVersion version;
  final ValueChanged<String>? onToast;

  /// Opens the new score made from this version.
  final ValueChanged<Score>? onOpen;

  @override
  State<EarlierVersionRow> createState() => _EarlierVersionRowState();
}

class _EarlierVersionRowState extends State<EarlierVersionRow> {
  _Asking? _asking;
  bool _busy = false;

  EarlierVersion get _version => widget.version;

  /// The score's title now, if it's still here.
  String get _title =>
      Library.shared.scoreByUid(_version.uid)?.title ?? _version.title;

  Future<void> _run(Future<void> Function() work) async {
    if (_busy) return;
    final l10n = context.l10n;
    final overlay = appOverlay(context);
    setState(() {
      _asking = null;
      _busy = true;
    });
    try {
      await work();
    } on Object catch (e, stack) {
      showProblemToast(
        overlay,
        'using an earlier version',
        e,
        stack,
        l10n.trashVersionFailed,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _restore() {
    final done = context.l10n.trashVersionRestored(_title);
    final toast = widget.onToast;
    unawaited(
      _run(() async {
        final restored = await withPagesInHand(
          _version,
          () => restoreEarlierVersion(_version),
        );
        if (restored) toast?.call(done);
      }),
    );
  }

  void _separate() {
    final title = context.l10n.trashVersionName(_title);
    unawaited(
      _run(() async {
        final made = await earlierVersionAsScore(_version, title: title);
        if (mounted) widget.onOpen?.call(made);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final small = EncoreText.sans(
      size: TextSize.footnote,
      color: EncoreColors.textMuted,
    );
    final live = scoreOfVersion(_version) != null;
    final deleted = !live && Library.shared.scoreByUid(_version.uid) != null;
    final when = DateFormat.MMMd(l10n.localeName)
        .add_jm()
        .format(_version.changedAt);
    final daysAgo = DateTime.now().difference(_version.changedAt).inDays;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 6, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 22,
                child: AppIcon(
                  TablerIcons.history,
                  size: 15,
                  color: EncoreColors.textPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(size: TextSize.body),
                    ),
                    Text(l10n.trashVersionPages(_version.pages), style: small),
                    Text(
                      l10n.trashVersionChanged(
                        when,
                        (Library.keepDays - daysAgo).clamp(0, Library.keepDays),
                      ),
                      style: small,
                    ),
                    if (!live)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          deleted
                              ? l10n.trashVersionScoreTrashed
                              : l10n.trashVersionScoreGone,
                          style: small,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          switch (_asking) {
            _Asking.restore => InlineConfirm(
              message: l10n.trashVersionRestoreConfirm(_title),
              confirmLabel: l10n.trashVersionRestore,
              onCancel: () => setState(() => _asking = null),
              onConfirm: _restore,
            ),
            _Asking.delete => InlineConfirm(
              message: l10n.trashVersionDeleteConfirm,
              confirmLabel: l10n.commonDelete,
              destructive: true,
              onCancel: () => setState(() => _asking = null),
              onConfirm: () => EarlierVersions.shared.remove(_version),
            ),
            null => Padding(
              padding: const EdgeInsetsDirectional.only(start: 24),
              child: Wrap(
                children: [
                  if (live)
                    _action(
                      l10n.trashVersionRestore,
                      EncoreColors.amber,
                      () => setState(() => _asking = _Asking.restore),
                    ),
                  _action(
                    l10n.trashVersionSeparate,
                    EncoreColors.amber,
                    _separate,
                  ),
                  _action(
                    l10n.commonDelete,
                    EncoreColors.rose,
                    () => setState(() => _asking = _Asking.delete),
                  ),
                ],
              ),
            ),
          },
        ],
      ),
    );
  }

  Widget _action(String label, Color color, VoidCallback onTap) => Tap(
    onTap: _busy ? null : onTap,
    radius: 9,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      child: Text(
        label,
        style: EncoreText.sans(
          size: TextSize.callout,
          weight: FontWeight.w500,
          color: _busy ? EncoreColors.disabledText : color,
        ),
      ),
    ),
  );
}
