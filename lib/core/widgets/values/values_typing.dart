import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../theme/encore_colors.dart';
import '../../theme/encore_theme.dart';
import '../../values/recent_values.dart';
import '../../values/value_match.dart';
import 'value_chips.dart';
import 'values_dropdown.dart';

/// Adding values by typing, on a desktop: Add opens a pill to type in,
/// with a list under it of recent and most used values, then of the
/// matches with how many scores use each, and a row adding what was
/// typed. ↑ ↓ move, Enter or Tab picks, Esc hides the list, commas split
/// several. Leaving the pill adds what's typed, and so does another Esc,
/// which closes what the pill is in.
class ValuesTyping extends StatefulWidget {
  const ValuesTyping({
    required this.hint,
    required this.vocab,
    required this.picked,
    required this.onAdd,
    required this.onBackspace,
    required this.onType,
    this.recentKey,
    this.only = false,
    this.countLabel,
    super.key,
  });

  final String hint;
  final Map<String, int> vocab;
  final List<String> picked;

  /// Values to add, all at once (commas split several).
  final ValueChanged<List<String>> onAdd;

  /// Backspace in the empty pill (marks, then takes out, the last chip).
  final VoidCallback onBackspace;

  /// Any typing (unmarks the last chip).
  final VoidCallback onType;
  final String? recentKey;

  /// Only values of [vocab] can be picked; Enter takes the top match.
  final bool only;

  /// See [ValuesDropdown.countLabel].
  final String Function(int count)? countLabel;

  @override
  State<ValuesTyping> createState() => _ValuesTypingState();
}

class _ValuesTypingState extends State<ValuesTyping> {
  final _text = TextEditingController();
  late final _focus = FocusNode(onKeyEvent: _key);
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  bool _adding = false;
  bool _listHidden = false;
  int _highlighted = -1;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_focusChanged);
  }

  @override
  void dispose() {
    _focus.removeListener(_focusChanged);
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _focusChanged() {
    if (_focus.hasFocus) {
      _portal.show();
      return;
    }
    // With [ValuesTyping.only], only an exact match is added.
    _addAll([_text.text]);
    _text.clear();
    _portal.hide();
    if (mounted) setState(() => _adding = false);
  }

  String get _query => _text.text.split(',').last.trim();

  List<DropRow> _rows(AppLocalizations l10n) {
    final q = _query;
    final vocab = widget.vocab;
    if (q.isEmpty) {
      final recent = [
        for (final v in RecentValues.shared.of(widget.recentKey ?? ''))
          if (!widget.picked.any((p) => sameValue(p, v)) &&
              (!widget.only || vocab.containsKey(v)))
            v,
      ].take(3).toList();
      final most = matchValues(
        vocab,
        '',
        picked: [...widget.picked, ...recent],
        max: 5,
      );
      return [
        if (recent.isNotEmpty) ...[
          dropHeading(l10n.valuesRecent),
          for (final v in recent) dropValue(v, vocab[v] ?? 0),
        ],
        if (most.isNotEmpty) ...[
          dropHeading(l10n.valuesMostUsed),
          for (final m in most) dropValue(m.value, m.count),
        ],
      ];
    }
    final exact = vocabSpelling(vocab, q);
    final matches = matchValues(vocab, q, picked: widget.picked, max: 6);
    // An exact match goes first, so Enter takes it.
    if (exact != null) {
      final i = matches.indexWhere((m) => m.value == exact);
      if (i > 0) matches.insert(0, matches.removeAt(i));
    }
    final picked = widget.picked.any((p) => sameValue(p, q));
    return [
      for (final m in matches) dropValue(m.value, m.count),
      if (!widget.only && exact == null && !picked) dropCreate(q),
    ];
  }

  List<DropRow> _pickable(List<DropRow> rows) => [
    for (final r in rows)
      if (r.heading == null) r,
  ];

  void _changed(String text) {
    widget.onType();
    if (text.contains(',')) {
      final parts = text.split(',');
      final rest = parts.removeLast();
      _addAll(parts);
      _text.value = TextEditingValue(
        text: rest.trimLeft(),
        selection: TextSelection.collapsed(offset: rest.trimLeft().length),
      );
    }
    setState(() {
      _listHidden = false;
      _highlighted = _query.isEmpty ? -1 : 0;
    });
  }

  /// [typed] as the library spells it (or, [asTyped], as typed); null
  /// when empty, or not a value of the library with [ValuesTyping.only].
  String? _resolve(String typed, {bool asTyped = false}) {
    final t = typed.trim();
    if (t.isEmpty) return null;
    final v = asTyped ? t : vocabSpelling(widget.vocab, t) ?? t;
    if (widget.only && !widget.vocab.containsKey(v)) return null;
    if (widget.recentKey case final k?) RecentValues.shared.used(k, v);
    return v;
  }

  void _addAll(List<String> typed, {bool asTyped = false}) {
    final values = [for (final t in typed) ?_resolve(t, asTyped: asTyped)];
    if (values.isNotEmpty) widget.onAdd(values);
  }

  void _pick(DropRow r) {
    _addAll([r.value!], asTyped: r.create);
    _text.clear();
    setState(() => _highlighted = -1);
    _focus.requestFocus();
  }

  void _submit() {
    final rows = _pickable(_rows(context.l10n));
    if (_highlighted >= 0 && _highlighted < rows.length && !_listHidden) {
      _pick(rows[_highlighted]);
    } else if (widget.only) {
      if (rows.isNotEmpty) _pick(rows.first);
    } else {
      _addAll([_text.text]);
      _text.clear();
      setState(() => _highlighted = -1);
    }
    _focus.requestFocus();
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final rows = _pickable(_rows(context.l10n));
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.arrowDown || k == LogicalKeyboardKey.arrowUp) {
      if (rows.isEmpty) return KeyEventResult.ignored;
      final step = k == LogicalKeyboardKey.arrowDown ? 1 : rows.length - 1;
      setState(() {
        _listHidden = false;
        _highlighted = _highlighted < 0
            ? (step == 1 ? 0 : rows.length - 1)
            : (_highlighted + step) % rows.length;
      });
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.tab &&
        !HardwareKeyboard.instance.isShiftPressed &&
        _highlighted >= 0 &&
        !_listHidden &&
        _highlighted < rows.length) {
      _pick(rows[_highlighted]);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.escape) {
      if (!_listHidden) {
        setState(() => _listHidden = true);
        return KeyEventResult.handled;
      }
      // Goes on to close the card, and the pill goes without losing focus
      // first.
      _addAll([_text.text]);
      _text.clear();
      return KeyEventResult.ignored;
    }
    if (k == LogicalKeyboardKey.backspace && _text.text.isEmpty) {
      // Held down to clear the text: each value takes a press of its own.
      if (e is KeyDownEvent) widget.onBackspace();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    if (!_adding) {
      return AddValueButton(
        onTap: () {
          setState(() => _adding = true);
          // The pill's field exists only after this rebuild.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _adding) _focus.requestFocus();
          });
        },
      );
    }
    final rows = _rows(context.l10n);
    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (_) => rows.isEmpty || _listHidden
            ? const SizedBox.shrink()
            : CompositedTransformFollower(
                link: _link,
                targetAnchor: AlignmentDirectional.bottomStart.resolve(
                  Directionality.of(context),
                ),
                followerAnchor: AlignmentDirectional.topStart.resolve(
                  Directionality.of(context),
                ),
                offset: const Offset(0, 6),
                child: Align(
                  alignment: AlignmentDirectional.topStart,
                  child: TextFieldTapRegion(
                    child: ValuesDropdown(
                      rows: rows,
                      highlighted: _highlighted,
                      query: _query,
                      onPick: _pick,
                      countLabel: widget.countLabel,
                    ),
                  ),
                ),
              ),
        child: _pill(),
      ),
    );
  }

  Widget _pill() => Container(
    width: 160,
    height: 32,
    alignment: AlignmentDirectional.centerStart,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: EncoreColors.fill,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: EncoreColors.amber.withValues(alpha: 0.5)),
    ),
    child: TextField(
      controller: _text,
      focusNode: _focus,
      autocorrect: false,
      onChanged: _changed,
      onSubmitted: (_) => _submit(),
      // Enter keeps the pill open for the next value.
      onEditingComplete: () {},
      cursorColor: EncoreColors.amber,
      style: EncoreText.sans(size: TextSize.footnote),
      decoration: InputDecoration.collapsed(
        hintText: widget.hint,
        hintStyle: EncoreText.sans(
          size: TextSize.footnote,
          color: EncoreColors.textMuted,
        ),
      ),
    ),
  );
}
