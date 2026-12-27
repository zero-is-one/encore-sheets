import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/values/value_vocab.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'field_data.dart';
import 'fields_window_parts.dart';

/// A merge being decided: which of [names] are in it, and the name they
/// all get.
class MergeDraft {
  /// [keep]: the name kept to begin with, else the first one.
  MergeDraft(this.names, {String? keep})
    : on = {...names},
      keep = keep ?? names.first;

  /// Gives [name] another name, typed in.
  MergeDraft.rename(String name)
    : names = [name],
      on = {name},
      keep = name,
      other = name;

  final List<String> names;

  /// Those ticked.
  final Set<String> on;
  String keep;

  /// Another name, being typed; null while [keep] is used.
  String? other;

  bool get renames => names.length == 1;

  void toggle(String name) {
    if (!on.remove(name)) on.add(name);
    if (!on.contains(keep)) {
      keep = names.where(on.contains).firstOrNull ?? keep;
    }
  }

  String into(ValueKind kind) => other == null ? keep : kind.clean(other!);

  /// Whether anything would change.
  bool ready(ValueKind kind) {
    final to = into(kind);
    return to.isNotEmpty && on.any((n) => n != to);
  }
}

/// The names of [draft] to tick, the one to keep (or a new one to type),
/// and what a merge would change. Used by the look-alikes and by a merge
/// made by hand.
class MergeChoice extends StatefulWidget {
  const MergeChoice({
    required this.data,
    required this.draft,
    required this.onChanged,
    this.onSubmit,
    super.key,
  });

  final FieldData data;
  final MergeDraft draft;
  final VoidCallback onChanged;

  /// Enter in the name field.
  final VoidCallback? onSubmit;

  @override
  State<MergeChoice> createState() => _MergeChoiceState();
}

class _MergeChoiceState extends State<MergeChoice> {
  late final _other = _selected(
    TextEditingController(text: widget.draft.other),
  );

  MergeDraft get _d => widget.draft;

  static TextEditingController _selected(TextEditingController c) =>
      c..selection = TextSelection(baseOffset: 0, extentOffset: c.text.length);

  @override
  void dispose() {
    _other.dispose();
    super.dispose();
  }

  void _change(VoidCallback change) {
    setState(change);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!_d.renames)
          for (final n in _d.names)
            _NameRow(
              name: n,
              data: widget.data,
              on: _d.on.contains(n),
              kept: _d.other != null || !_d.on.contains(n) || _d.on.length < 2
                  ? null
                  : _d.keep == n,
              onToggle: () => _change(() => _d.toggle(n)),
              onKeep: () => _change(() => _d.keep = n),
            ),
        if (_d.other != null)
          Padding(
            padding: EdgeInsets.only(top: _d.renames ? 0 : 8),
            child: _otherField(l10n),
          )
        else
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FieldsLink(
              label: l10n.fieldsOtherName,
              icon: TablerIcons.pencil,
              quiet: true,
              onTap: () => _change(() {
                _d.other = _d.keep;
                _selected(_other..text = _d.keep);
              }),
            ),
          ),
        const SizedBox(height: 10),
        _summary(l10n),
      ],
    );
  }

  Widget _otherField(AppLocalizations l10n) => Container(
    height: 48,
    padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
    decoration: BoxDecoration(
      color: EncoreColors.fillFaint,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: EncoreColors.border),
    ),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            controller: _other,
            autofocus: true,
            onChanged: (v) => _change(() => _d.other = v),
            onSubmitted: (_) => widget.onSubmit?.call(),
            style: EncoreText.sans(size: TextSize.body),
            cursorColor: EncoreColors.amber,
            decoration: InputDecoration.collapsed(
              hintText: l10n.fieldsOtherNameHint,
              hintStyle: EncoreText.sans(
                size: TextSize.body,
                color: EncoreColors.textMuted,
              ),
            ),
          ),
        ),
        if (!_d.renames)
          Tap(
            onTap: () => _change(() => _d.other = null),
            radius: 10,
            tooltip: l10n.fieldsOtherNameBack,
            child: const Padding(
              padding: EdgeInsets.all(12),
              child: AppIcon(TablerIcons.x, size: 14),
            ),
          ),
      ],
    ),
  );

  Widget _summary(AppLocalizations l10n) {
    final data = widget.data;
    final into = _d.into(data.kind);
    final style = EncoreText.sans(
      size: TextSize.callout,
      color: EncoreColors.textSecondary,
    );
    if (!_d.ready(data.kind)) {
      return _d.renames
          ? const SizedBox.shrink()
          : Text(l10n.fieldsNothing, style: style);
    }
    final both = data.both({..._d.on, into});
    return Text(
      [
        l10n.fieldsChange(data.changed(_d.on, into), into),
        if (both > 0) l10n.fieldsBoth(both),
        if (!_d.on.contains(into) && data.count(into) > 0)
          l10n.fieldsJoins(into),
      ].join(' '),
      style: style,
    );
  }
}

/// One name of a merge: a tick, how many scores have it with some of their
/// titles, and Keep. [kept] null: there's nothing to choose.
class _NameRow extends StatelessWidget {
  const _NameRow({
    required this.name,
    required this.data,
    required this.on,
    required this.kept,
    required this.onToggle,
    required this.onKeep,
  });

  final String name;
  final FieldData data;
  final bool on;
  final bool? kept;
  final VoidCallback onToggle;
  final VoidCallback onKeep;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 6,
    children: [
      Expanded(
        child: MergeSemantics(
          child: Semantics(
            checked: on,
            child: Tap(
              onTap: onToggle,
              radius: 10,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                child: Row(
                  spacing: 12,
                  children: [
                    TickIcon(on: on),
                    Expanded(child: _text(context.l10n)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      if (kept case final kept?) _keep(context.l10n, kept: kept),
    ],
  );

  Widget _text(AppLocalizations l10n) {
    final scores = data.scores[name] ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 1,
      children: [
        Text(
          name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: EncoreText.sans(
            size: TextSize.body,
            color: on ? EncoreColors.textPrimary : EncoreColors.textMuted,
          ),
        ),
        Text(
          [
            l10n.categoriesScores(scores.length),
            if (scores.isNotEmpty)
              scores.take(4).map((s) => s.title).join(', '),
          ].join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textMuted,
          ),
        ),
      ],
    );
  }

  Widget _keep(AppLocalizations l10n, {required bool kept}) => Tap(
    onTap: onKeep,
    radius: 14,
    selected: kept,
    color: kept
        ? EncoreColors.amber.withValues(alpha: 0.16)
        : Colors.transparent,
    border: Border.all(color: kept ? EncoreColors.amber : EncoreColors.border),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Text(
        kept ? l10n.fieldsKept : l10n.fieldsKeep,
        style: EncoreText.sans(
          size: TextSize.footnote,
          weight: FontWeight.w500,
          color: kept ? EncoreColors.amber : EncoreColors.textSecondary,
        ),
      ),
    ),
  );
}
