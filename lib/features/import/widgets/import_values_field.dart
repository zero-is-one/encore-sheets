import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// A labelled field of picked [values], edited like the Metadata popup's
/// lists: each value a chip with ✕, then Add, which opens a pill to type
/// in (commas split several), saved on Enter or leaving it. While typing,
/// the unpicked [suggestions] that match sit underneath to tap. With
/// [onlySuggestions] only those can be picked (Enter takes the best
/// match); [single] keeps one value at most (a new one replaces it).
class ImportValuesField extends StatefulWidget {
  const ImportValuesField({
    required this.icon,
    required this.label,
    required this.values,
    required this.suggestions,
    required this.onChanged,
    this.onlySuggestions = false,
    this.single = false,
    super.key,
  });

  final IconData icon;
  final String label;
  final List<String> values;
  final List<String> suggestions;
  final ValueChanged<List<String>> onChanged;
  final bool onlySuggestions;
  final bool single;

  @override
  State<ImportValuesField> createState() => _ImportValuesFieldState();
}

class _ImportValuesFieldState extends State<ImportValuesField> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _commit(leaving: true);
    });
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool _picked(String v) =>
      widget.values.any((x) => x.toLowerCase() == v.toLowerCase());

  /// Unpicked suggestions containing what's typed (after the last comma),
  /// those starting with it first; at most eight.
  List<String> get _matches => _matchesFor(_text.text.split(',').last);

  List<String> _matchesFor(String typed) {
    final q = typed.trim().toLowerCase();
    final found =
        [
          for (final s in widget.suggestions)
            if (!_picked(s) && s.toLowerCase().contains(q)) s,
        ]..sort((a, b) {
          final sa = a.toLowerCase().startsWith(q) ? 0 : 1;
          final sb = b.toLowerCase().startsWith(q) ? 0 : 1;
          return sa != sb
              ? sa - sb
              : a.toLowerCase().compareTo(b.toLowerCase());
        });
    return found.take(8).toList();
  }

  /// What a typed piece adds: itself, or with [ImportValuesField
  /// .onlySuggestions] the suggestion it names (or, unless [leaving], its
  /// best match).
  String? _resolve(String typed, {required bool leaving}) {
    if (typed.isEmpty) return null;
    if (!widget.onlySuggestions) return typed;
    final lower = typed.toLowerCase();
    for (final s in widget.suggestions) {
      if (s.toLowerCase() == lower) return s;
    }
    return leaving ? null : _matchesFor(typed).firstOrNull;
  }

  void _add(List<String> added) {
    final fresh = <String>[];
    for (final v in added) {
      final dup = [...widget.values, ...fresh];
      if (!dup.any((x) => x.toLowerCase() == v.toLowerCase())) fresh.add(v);
    }
    if (fresh.isEmpty) return;
    widget.onChanged(
      widget.single ? [fresh.last] : [...widget.values, ...fresh],
    );
  }

  /// Enter or leaving the pill: adds what's typed; leaving also closes it.
  void _commit({bool leaving = false}) {
    final added = [
      for (final t in _text.text.split(','))
        ?_resolve(t.trim(), leaving: leaving),
    ];
    _text.clear();
    _add(added);
    if (leaving && mounted) setState(() => _adding = false);
  }

  void _pick(String s) {
    _text.clear();
    _add([s]);
    _focus.requestFocus();
  }

  void _remove(String v) => widget.onChanged([
    for (final x in widget.values)
      if (x != v) x,
  ]);

  @override
  Widget build(BuildContext context) {
    final matches = _adding && _focus.hasFocus
        ? _matches
        : const <String>[];
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Row(
            spacing: 12,
            children: [
              SizedBox(
                width: 22,
                child: AppIcon(
                  widget.icon,
                  size: 15,
                  color: EncoreColors.white(0.8),
                ),
              ),
              Text(widget.label, style: EncoreText.sans(size: 14)),
            ],
          ),
          // Taps on the suggestions count as inside the pill, so it stays
          // open (and focused) for them.
          TextFieldTapRegion(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final v in widget.values) _chip(v),
                    if (_adding) _field() else _addButton(),
                  ],
                ),
                if (matches.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [for (final m in matches) _suggestion(m)],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String v) => Container(
    height: 32,
    padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
    decoration: BoxDecoration(
      color: EncoreColors.white(0.07),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [
        Text(v, style: EncoreText.sans(size: 12.5)),
        Tooltip(
          message: context.l10n.importOptionsRemoveValue(v),
          child: Tap(
            onTap: () => _remove(v),
            radius: 12,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: AppIcon(
                TablerIcons.x,
                size: 11,
                color: EncoreColors.white(0.6),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _addButton() => Tap(
    onTap: () {
      setState(() => _adding = true);
      _focus.requestFocus();
    },
    radius: 16,
    border: Border.all(color: EncoreColors.white(0.25)),
    child: Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          AppIcon(TablerIcons.plus, size: 11, color: EncoreColors.white(0.7)),
          Text(
            context.l10n.detailsFieldEmpty,
            style: EncoreText.sans(size: 12.5, color: EncoreColors.white(0.7)),
          ),
        ],
      ),
    ),
  );

  Widget _field() => Container(
    width: 160,
    height: 32,
    alignment: AlignmentDirectional.centerStart,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: EncoreColors.white(0.05),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: EncoreColors.amber.withValues(alpha: 0.5)),
    ),
    child: TextField(
      controller: _text,
      focusNode: _focus,
      autocorrect: false,
      onSubmitted: (_) {
        _commit();
        _focus.requestFocus();
      },
      cursorColor: EncoreColors.amber,
      style: EncoreText.sans(size: 12.5),
      decoration: InputDecoration.collapsed(
        hintText: widget.onlySuggestions
            ? context.l10n.importOptionsPickHint
            : context.l10n.importOptionsValuesHint,
        hintStyle: EncoreText.sans(size: 12.5, color: EncoreColors.white(0.3)),
      ),
    ),
  );

  /// A matching suggestion to tap in, outlined like Add.
  Widget _suggestion(String m) => Tap(
    onTap: () => _pick(m),
    radius: 16,
    color: EncoreColors.white(0.04),
    child: Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          AppIcon(TablerIcons.plus, size: 11, color: EncoreColors.white(0.5)),
          Text(
            m,
            style: EncoreText.sans(
              size: 12.5,
              color: EncoreColors.white(0.75),
            ),
          ),
        ],
      ),
    ),
  );
}
