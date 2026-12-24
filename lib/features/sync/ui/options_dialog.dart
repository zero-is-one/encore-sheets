import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../import/cloud/widgets/cloud_dialog.dart';
import '../model/sync_options.dart';
import 'sync_texts.dart';

/// Every option of a sync in [mode], each saved as soon as it changes
/// ([onChanged]), with the rules between them applied.
Future<void> showSyncOptions(
  BuildContext context, {
  required SyncMode mode,
  required SyncOptions options,
  required bool seesAllFiles,
  required ValueChanged<SyncOptions> onChanged,
}) => showCloudDialog<void>(
  context,
  maxWidth: 520,
  maxHeight: 720,
  child: _OptionsBody(
    mode: mode,
    initial: options,
    seesAllFiles: seesAllFiles,
    onChanged: onChanged,
  ),
);

/// Where the scores a sync deletes go: the Trash, on this device and on
/// another one. A cloud folder has none, so there they're erased for good.
String _deleteNote(AppLocalizations l10n, SyncMode mode, SyncDirection d) =>
    switch ((mode, d)) {
      (SyncMode.cloud, SyncDirection.toOther) => l10n.syncOptDeleteNoteCloud,
      (SyncMode.cloud, SyncDirection.twoWay) => l10n.syncOptDeleteNoteBoth(
        Library.keepDays,
      ),
      _ => l10n.syncOptDeleteNote,
    };

class _OptionsBody extends StatefulWidget {
  const _OptionsBody({
    required this.mode,
    required this.initial,
    required this.seesAllFiles,
    required this.onChanged,
  });

  final SyncMode mode;
  final SyncOptions initial;
  final bool seesAllFiles;
  final ValueChanged<SyncOptions> onChanged;

  @override
  State<_OptionsBody> createState() => _OptionsBodyState();
}

class _OptionsBodyState extends State<_OptionsBody> {
  late SyncOptions _o = widget.initial;

  void _set(SyncOptions o) {
    setState(() => _o = o);
    widget.onChanged(o);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final mode = widget.mode;
    Widget toggle(
      String label,
      bool value,
      SyncOptions Function(bool) next, {
      String? note,
    }) => _ToggleRow(
      label: label,
      note: note,
      value: value,
      onTap: () => _set(next(!value)),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: CloudDialogTitle(l10n.syncOptionsTitle)),
            IconButton(
              tooltip: l10n.commonClose,
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (mode != SyncMode.backup) ...[
                  _Label(l10n.syncOptDirection),
                  _Radios<SyncDirection>(
                    values: SyncDirection.values,
                    value: _o.direction,
                    label: (d) => l10n.directionName(d, mode),
                    onChanged: (v) => _set(SyncRules.withDirection(_o, v)),
                  ),
                ],
                _Label(l10n.syncWhenBothChanged),
                _Radios<MergeRule>(
                  values: MergeRule.values,
                  value: _o.rule,
                  label: (r) => l10n.ruleName(r, mode),
                  onChanged: (v) => _set(_o.copyWith(rule: v)),
                ),
                _Label(l10n.syncOptWhat),
                if (SyncRules.showsAddDelete(_o))
                  toggle(
                    l10n.syncOptAddNew,
                    _o.addNew,
                    (v) => _o.copyWith(addNew: v),
                  ),
                if (SyncRules.deleteAllowed(_o))
                  toggle(
                    l10n.syncOptDelete,
                    _o.delete,
                    (v) => _o.copyWith(delete: v),
                    note: _deleteNote(l10n, mode, _o.direction),
                  ),
                toggle(
                  l10n.syncOptDetails,
                  _o.details,
                  (v) => _o.copyWith(details: v),
                ),
                toggle(
                  l10n.syncOptAnnotations,
                  _o.annotations,
                  (v) => _o.copyWith(annotations: v),
                ),
                toggle(l10n.syncOptMidi, _o.midi, (v) => _o.copyWith(midi: v)),
                toggle(
                  l10n.syncOptGroups,
                  _o.groups,
                  (v) => _o.copyWith(groups: v),
                ),
                toggle(
                  l10n.syncOptNotes,
                  _o.notes,
                  (v) => _o.copyWith(notes: v),
                ),
                _Label(l10n.syncOptAudioFiles),
                _Radios<AudioMode>(
                  values: AudioMode.values,
                  value: _o.audio,
                  label: l10n.audioModeName,
                  onChanged: (v) => _set(_o.copyWith(audio: v)),
                ),
                if (mode == SyncMode.cloud && widget.seesAllFiles) ...[
                  _Label(l10n.syncOptFolder),
                  toggle(
                    l10n.syncOptCheckChanged,
                    _o.checkChanged,
                    (v) => _o.copyWith(checkChanged: v),
                    note: l10n.syncOptCheckChangedNote,
                  ),
                  if (SyncRules.searchNewAllowed(_o))
                    toggle(
                      l10n.syncOptSearchNew,
                      _o.searchNew,
                      (v) => _o.copyWith(searchNew: v),
                      note: l10n.syncOptSearchNewNote,
                    ),
                ],
                _Label(l10n.syncOptWhileSyncing),
                toggle(
                  l10n.syncOptKeepScreenOn,
                  _o.keepScreenOn,
                  (v) => _o.copyWith(keepScreenOn: v),
                ),
                toggle(
                  l10n.syncOnlyDifferences,
                  _o.onlyDifferences,
                  (v) => _o.copyWith(onlyDifferences: v),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// One of [values], as radio buttons.
class _Radios<T> extends StatelessWidget {
  const _Radios({
    required this.values,
    required this.value,
    required this.label,
    required this.onChanged,
  });

  final List<T> values;
  final T value;
  final String Function(T) label;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => RadioGroup<T>(
    groupValue: value,
    onChanged: (v) {
      if (v != null) onChanged(v);
    },
    child: Column(
      children: [
        for (final v in values)
          RadioListTile<T>(
            value: v,
            activeColor: EncoreColors.amber,
            contentPadding: EdgeInsets.zero,
            title: Text(label(v), style: EncoreText.sans(size: TextSize.body)),
          ),
      ],
    ),
  );
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 18, 0, 6),
    child: Text(
      text,
      style: EncoreText.label(color: EncoreColors.textTertiary),
    ),
  );
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.label,
    required this.value,
    required this.onTap,
    this.note,
  });

  final String label;
  final String? note;
  final bool value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    toggled: value,
    label: label,
    child: InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: EncoreText.sans(size: TextSize.body)),
                  if (note != null)
                    Text(
                      note!,
                      style: EncoreText.sans(
                        size: TextSize.footnote,
                        color: EncoreColors.textTertiary,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            EncoreSwitch(value: value, onTap: onTap),
          ],
        ),
      ),
    ),
  );
}
