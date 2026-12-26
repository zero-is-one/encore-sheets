import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../theme/encore_colors.dart';
import '../../theme/encore_theme.dart';
import '../../values/value_match.dart';
import '../../values/value_vocab.dart';
import '../../values/values_edit.dart';
import 'value_chips.dart';
import 'values_picker_sheet.dart';
import 'values_typing.dart';

export '../../values/value_vocab.dart' show ValueHint;
export '../../values/values_edit.dart' show ValueCounts;

/// Whether values fields here are picked by touch (a picker sheet) rather
/// than typed (a dropdown): on Android and iOS.
bool touchFirst(BuildContext context) => switch (Theme.of(context).platform) {
  TargetPlatform.android ||
  TargetPlatform.iOS ||
  TargetPlatform.fuchsia => true,
  _ => false,
};

/// A list field (composers, genres, tags…) as chips, each with a
/// ✕, then Add. [vocab] is what the library already uses (value → how
/// many scores), offered as suggestions:
///
/// - On a desktop, Add opens a pill to type in with a dropdown of
///   suggestions under it ([ValuesTyping]).
/// - On a touchscreen, Add opens a picker sheet ([ValuesPickerSheet]),
///   and [hints] (values the score probably has) sit under the chips in
///   sky blue, one tap each.
///
/// [counts] holds how many of the [of] edited scores have each value: in
/// a batch edit a value only some have is an outlined chip saying "2 of
/// 5", which a tap gives to all. [only] takes values of [vocab] only;
/// [single] keeps one value at most. With [splitCommas] a value can't have a
/// comma: "Bach, Handel" typed is two.
class ValuesField extends StatefulWidget {
  const ValuesField({
    required this.label,
    required this.counts,
    required this.vocab,
    required this.onChanged,
    this.of = 1,
    this.recentKey,
    this.hints = const [],
    this.accent = false,
    this.only = false,
    this.single = false,
    this.splitCommas = false,
    this.touch,
    this.dotOf,
    this.countLabel,
    super.key,
  });

  /// One score's [values].
  factory ValuesField.list({
    required String label,
    required List<String> values,
    required Map<String, int> vocab,
    required ValueChanged<List<String>> onChanged,
    String? recentKey,
    List<ValueHint> hints = const [],
    bool accent = false,
    bool only = false,
    bool single = false,
    bool splitCommas = false,
    Color? Function(String value)? dotOf,
    String Function(int count)? countLabel,
    Key? key,
  }) => ValuesField(
    label: label,
    counts: countValues([values]),
    vocab: vocab,
    onChanged: (c) => onChanged([
      for (final e in c.entries)
        if (e.value > 0) e.key,
    ]),
    recentKey: recentKey,
    hints: hints,
    accent: accent,
    only: only,
    single: single,
    splitCommas: splitCommas,
    dotOf: dotOf,
    countLabel: countLabel,
    key: key,
  );

  /// The field's name: the picker sheet's title, the pill's hint.
  final String label;
  final ValueCounts counts;
  final Map<String, int> vocab;
  final ValueChanged<ValueCounts> onChanged;
  final int of;

  /// Where this field's recent picks are kept ([RecentValues]).
  final String? recentKey;
  final List<ValueHint> hints;
  final bool accent;
  final bool only;
  final bool single;
  final bool splitCommas;

  /// A colored dot before a value's chip (its category's color), or null.
  final Color? Function(String value)? dotOf;

  /// How a value's use count reads in the dropdown ("3 setlists"); null:
  /// "3 scores".
  final String Function(int count)? countLabel;

  /// Touch (picker sheet) or desktop (dropdown); null: [touchFirst].
  final bool? touch;

  @override
  State<ValuesField> createState() => _ValuesFieldState();
}

class _ValuesFieldState extends State<ValuesField> {
  /// The last chip is marked: the next Backspace takes it out.
  bool _armed = false;

  /// How many chips show at first: a batch edit may have thousands, too
  /// many to build. "+N" doubles it ([MoreValuesButton]).
  int _max = 30;

  /// The values as last changed, so changes made before the field is
  /// built again (a comma, then Enter) build on each other.
  late ValueCounts _latest = widget.counts;

  @override
  void didUpdateWidget(ValuesField old) {
    super.didUpdateWidget(old);
    _latest = widget.counts;
  }

  void _change(ValueCounts next) {
    _armed = false;
    _latest = next;
    widget.onChanged(next);
  }

  List<MapEntry<String, int>> get _on => [
    for (final e in widget.counts.entries)
      if (e.value > 0) e,
  ];

  void _add(List<String> values) {
    var next = _latest;
    for (final v in values) {
      next = withValue(next, v, widget.of, single: widget.single);
    }
    _change(next);
  }

  void _remove(String v) => _change(withoutValue(_latest, v));

  void _backspace() {
    final on = shownValues(widget.counts, widget.of, _max);
    if (on.isEmpty) return;
    if (_armed) {
      _remove(on.last.key);
    } else {
      setState(() => _armed = true);
    }
  }

  void _openSheet() => ValuesPickerSheet.open(
    context,
    ValuesPickerSheet(
      title: widget.label,
      counts: _latest,
      of: widget.of,
      vocab: widget.vocab,
      recentKey: widget.recentKey,
      only: widget.only,
      single: widget.single,
      splitCommas: widget.splitCommas,
      onChanged: _change,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final touch = widget.touch ?? touchFirst(context);
    final on = _on;
    final shown = shownValues(widget.counts, widget.of, _max);
    final chips = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final (i, e) in shown.indexed)
          ValueChip(
            value: e.key,
            accent: widget.accent,
            dot: widget.dotOf?.call(e.key),
            armed: _armed && i == shown.length - 1,
            part: e.value < widget.of
                ? l10n.valuesPartOf(e.value, widget.of)
                : null,
            giveToAll: l10n.valuesGiveToAll(widget.of),
            onTap: () => _add([e.key]),
            onRemove: () => _remove(e.key),
          ),
        if (shown.length < on.length)
          MoreValuesButton(
            count: on.length - shown.length,
            onTap: () => setState(() {
              _armed = false;
              _max *= 2;
            }),
          ),
        if (touch)
          AddValueButton(onTap: _openSheet)
        else
          ValuesTyping(
            hint: widget.label,
            vocab: widget.vocab,
            picked: [
              for (final e in on)
                if (e.value >= widget.of) e.key,
            ],
            recentKey: widget.recentKey,
            only: widget.only,
            countLabel: widget.countLabel,
            onAdd: _add,
            onBackspace: _backspace,
            onType: () {
              if (_armed) setState(() => _armed = false);
            },
          ),
      ],
    );
    // Suggestions the scores all have already go.
    final hints = [
      for (final h in widget.hints)
        if (!on.any((e) => e.value >= widget.of && sameValue(e.key, h.value)))
          h,
    ];
    if (!touch || hints.isEmpty) return chips;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [chips, _hints(l10n, hints)],
    );
  }

  Widget _hints(AppLocalizations l10n, List<ValueHint> hints) => Wrap(
    spacing: 6,
    runSpacing: 6,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(
        l10n.valuesSuggested,
        style: EncoreText.sans(
          size: TextSize.caption,
          color: EncoreColors.textMuted,
        ),
      ),
      for (final h in hints)
        HintChip(
          value: h.value,
          why: h.composer == null
              ? l10n.valuesFromName
              : l10n.valuesFromComposer(h.shared, h.of, h.composer!),
          onTap: () => _add([h.value]),
        ),
      if (hints.length > 1 && !widget.single)
        GestureDetector(
          onTap: () => _add([for (final h in hints) h.value]),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Text(
              l10n.valuesAddAll,
              style: EncoreText.sans(
                size: TextSize.footnote,
                weight: FontWeight.w600,
                color: EncoreColors.sky,
              ),
            ),
          ),
        ),
    ],
  );
}
