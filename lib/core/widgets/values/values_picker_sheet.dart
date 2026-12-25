import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../motion.dart';
import '../../theme/encore_colors.dart';
import '../../theme/encore_theme.dart';
import '../../values/recent_values.dart';
import '../../values/value_match.dart';
import '../../values/values_edit.dart';
import '../encore_widgets.dart';
import 'value_chips.dart';
import 'values_picker_rows.dart';

/// Picking values on a touchscreen: a sheet with a search box, the values
/// picked so far, then recent values and every value A–Z (or, while
/// searching, the matches, a near spelling and a row adding what was
/// typed). Rows are checkboxes. A value only some of the [of] scores
/// have shows a half tick and "2 of 5"; tapping it goes to all, then
/// none, then back. Each change goes to [onChanged] at once.
///
/// A side sheet in a wide landscape window, else a bottom sheet.
class ValuesPickerSheet extends StatefulWidget {
  const ValuesPickerSheet({
    required this.title,
    required this.counts,
    required this.of,
    required this.vocab,
    required this.onChanged,
    this.recentKey,
    this.only = false,
    this.single = false,
    this.splitCommas = false,
    super.key,
  });

  final String title;
  final ValueCounts counts;
  final int of;
  final Map<String, int> vocab;
  final ValueChanged<ValueCounts> onChanged;
  final String? recentKey;
  final bool only;
  final bool single;

  /// Commas in a new value split it into several.
  final bool splitCommas;

  /// Shows the sheet over [context].
  static Future<void> open(BuildContext context, ValuesPickerSheet sheet) {
    final size = MediaQuery.sizeOf(context);
    if (size.width >= 720 && size.width > size.height) {
      return showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel: MaterialLocalizations.of(context)
            .modalBarrierDismissLabel,
        barrierColor: Colors.black54,
        transitionDuration: motion(context, const Duration(milliseconds: 180)),
        pageBuilder: (_, _, _) => Align(
          alignment: AlignmentDirectional.centerEnd,
          child: SizedBox(
            width: 420,
            height: double.infinity,
            child: Material(
              color: EncoreColors.ink,
              borderRadius: const BorderRadiusDirectional.horizontal(
                start: Radius.circular(20),
              ).resolve(Directionality.of(context)),
              clipBehavior: Clip.antiAlias,
              child: SafeArea(child: sheet),
            ),
          ),
        ),
        transitionBuilder: (_, a, _, child) => SlideTransition(
          position: Tween(
            begin: Offset(
              Directionality.of(context) == TextDirection.rtl ? -1 : 1,
              0,
            ),
            end: Offset.zero,
          ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(a),
          child: child,
        ),
      );
    }
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: EncoreColors.ink,
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
        child: SizedBox(
          height: math.min(760, MediaQuery.sizeOf(c).height * 0.8),
          child: sheet,
        ),
      ),
    );
  }

  @override
  State<ValuesPickerSheet> createState() => _ValuesPickerSheetState();
}

class _ValuesPickerSheetState extends State<ValuesPickerSheet> {
  final _search = TextEditingController();
  late ValueCounts _counts = {...widget.counts};

  /// What each value started as, for the half → all → none → half cycle.
  late final ValueCounts _start = {...widget.counts};

  /// Values added here that the library doesn't use yet, listed too.
  final List<String> _added = [];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  int _count(String v) => _counts[v] ?? 0;

  void _set(ValueCounts next) {
    setState(() => _counts = next);
    widget.onChanged(next);
  }

  /// Ticks [v] on (for all), or steps it along its cycle.
  void _toggle(String value) {
    // The spelling these scores use, if they have it.
    final v =
        _counts.keys.where((k) => sameValue(k, value)).firstOrNull ?? value;
    if (widget.single) {
      _pickOn(v);
      Navigator.of(context).maybePop();
      return;
    }
    final c = _count(v), was = _start[v] ?? 0;
    final half = was > 0 && was < widget.of;
    if (c >= widget.of) {
      _set(withoutValue(_counts, v));
    } else if (c == 0 && half) {
      _set({..._counts, v: was});
    } else {
      _pickOn(v);
    }
  }

  void _pickOn(String v) {
    if (widget.recentKey case final k?) RecentValues.shared.used(k, v);
    _set(withValue(_counts, v, widget.of, single: widget.single));
  }

  void _create(String typed) {
    if (widget.splitCommas && typed.contains(',')) {
      for (final part in typed.split(',')) {
        final v = part.trim();
        if (v.isEmpty) continue;
        final known = vocabSpelling(_vocab, v);
        if (known == null) _added.add(v);
        _pickOn(known ?? v);
      }
      return setState(_search.clear);
    }
    final v = typed.trim();
    if (v.isEmpty) return;
    if (!widget.vocab.containsKey(v) && !_added.contains(v)) _added.add(v);
    _search.clear();
    _toggle(v);
  }

  /// Enter in the search box: the top match, else a new value.
  void _submit() {
    final q = _search.text.trim();
    if (q.isEmpty) return;
    final top = matchValues(_vocab, q, max: 1).firstOrNull?.value;
    final exact = vocabSpelling(_vocab, q);
    if (exact != null) {
      _search.clear();
      // These scores may spell it otherwise.
      if (countOf(_counts, exact) < widget.of) _toggle(exact);
    } else if (top != null && widget.only) {
      _search.clear();
      _toggle(top);
    } else if (!widget.only) {
      _create(q);
    }
    setState(() {});
  }

  /// The library's values, the ones picked here and those added here.
  Map<String, int> get _vocab => {
    ...widget.vocab,
    for (final v in [..._counts.keys, ..._added])
      if (!_known.contains(foldValue(v))) v: 0,
  };

  /// [ValuesPickerSheet.vocab]'s values, folded.
  late final Set<String> _known = {
    for (final v in widget.vocab.keys) foldValue(v),
  };

  /// Chips above the list at most, but for values all the scores have.
  static const _maxChips = 12;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final on = _counts.values.where((n) => n > 0).length;
    final shown = shownValues(_counts, widget.of, _maxChips);
    final vocab = _vocab;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 10, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.title,
                  style: EncoreText.serif(size: TextSize.headline),
                ),
              ),
              SoftButton(
                label: l10n.commonDone,
                height: 36,
                radius: 10,
                fontSize: 13,
                horizontal: 14,
                bordered: false,
                onTap: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
        ),
        _searchBox(l10n),
        if (on > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final MapEntry(key: v) in shown)
                  ValueChip(
                    value: v,
                    accent: true,
                    part: _count(v) < widget.of
                        ? l10n.valuesPartOf(_count(v), widget.of)
                        : null,
                    giveToAll: l10n.valuesGiveToAll(widget.of),
                    onTap: () => _pickOn(v),
                    onRemove: () => _set(withoutValue(_counts, v)),
                  ),
                // The rest are ticked in the list below.
                if (shown.length < on)
                  MoreValuesButton(count: on - shown.length),
              ],
            ),
          ),
        Container(height: 1, color: EncoreColors.fill),
        Expanded(
          child: ValuesPickerRows(
            query: _search.text,
            vocab: vocab,
            counts: _counts,
            of: widget.of,
            recent: widget.recentKey == null
                ? const []
                : RecentValues.shared.of(widget.recentKey!),
            only: widget.only,
            onToggle: _toggle,
            onCreate: _create,
          ),
        ),
      ],
    );
  }

  Widget _searchBox(AppLocalizations l10n) => Container(
    height: 44,
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: EncoreColors.fill,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: EncoreColors.border),
    ),
    child: Row(
      spacing: 8,
      children: [
        AppIcon(TablerIcons.search, size: 16, color: EncoreColors.textMuted),
        Expanded(
          child: TextField(
            controller: _search,
            autofocus: true,
            autocorrect: false,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _submit(),
            onEditingComplete: () {},
            cursorColor: EncoreColors.amber,
            style: EncoreText.sans(size: TextSize.body),
            decoration: InputDecoration.collapsed(
              hintText: widget.only ? l10n.valuesSearchOnly : l10n.valuesSearch,
              hintStyle: EncoreText.sans(
                size: TextSize.body,
                color: EncoreColors.textMuted,
              ),
            ),
          ),
        ),
        if (_search.text.isNotEmpty)
          Tap(
            onTap: () => setState(_search.clear),
            radius: 12,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: AppIcon(
                TablerIcons.x,
                size: 13,
                color: EncoreColors.textTertiary,
              ),
            ),
          ),
      ],
    ),
  );
}
