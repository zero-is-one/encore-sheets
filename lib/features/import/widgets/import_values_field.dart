import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// A labelled field of picked [values] (chips with ×) and a text box that
/// suggests from [suggestions] as you type. Return or a comma adds what's
/// typed, or with [onlySuggestions] the best match. [single] keeps one
/// value at most (a new one replaces it).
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

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Unpicked suggestions containing what's typed, those starting with it
  /// first; at most eight.
  List<String> get _matches {
    final q = _text.text.trim().toLowerCase();
    final picked = {for (final v in widget.values) v.toLowerCase()};
    final found =
        [
          for (final s in widget.suggestions)
            if (!picked.contains(s.toLowerCase()) &&
                s.toLowerCase().contains(q))
              s,
        ]..sort((a, b) {
          final sa = a.toLowerCase().startsWith(q) ? 0 : 1;
          final sb = b.toLowerCase().startsWith(q) ? 0 : 1;
          return sa != sb
              ? sa - sb
              : a.toLowerCase().compareTo(b.toLowerCase());
        });
    return found.take(8).toList();
  }

  void _add(String value) {
    final v = value.trim();
    _text.clear();
    if (v.isEmpty) return;
    if (widget.values.any((x) => x.toLowerCase() == v.toLowerCase())) return;
    widget.onChanged(widget.single ? [v] : [...widget.values, v]);
  }

  /// Return or comma: what's typed, or the best match when only
  /// suggestions may be picked.
  void _commit() {
    final typed = _text.text.replaceAll(',', '').trim();
    if (!widget.onlySuggestions) return _add(typed);
    final exact = widget.suggestions.where(
      (s) => s.toLowerCase() == typed.toLowerCase(),
    );
    final matches = _matches;
    if (exact.isNotEmpty) return _add(exact.first);
    if (typed.isNotEmpty && matches.isNotEmpty) return _add(matches.first);
    _text.clear();
  }

  void _remove(String value) => widget.onChanged([
    for (final v in widget.values)
      if (v != value) v,
  ]);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final matches = _focus.hasFocus ? _matches : const <String>[];
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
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
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final v in widget.values)
                _ValueChip(
                  label: v,
                  tooltip: l10n.importOptionsRemoveValue(v),
                  onRemove: () => _remove(v),
                ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 140, maxWidth: 260),
                child: IntrinsicWidth(
                  child: TextField(
                    controller: _text,
                    focusNode: _focus,
                    autocorrect: false,
                    cursorColor: EncoreColors.amber,
                    style: EncoreText.sans(size: 13.5),
                    textInputAction: TextInputAction.done,
                    inputFormatters: [_CommaCommits(_commit)],
                    onSubmitted: (_) {
                      _commit();
                      _focus.requestFocus();
                    },
                    decoration: InputDecoration.collapsed(
                      hintText: widget.onlySuggestions
                          ? l10n.importOptionsPickHint
                          : l10n.importOptionsValuesHint,
                      hintStyle: EncoreText.sans(
                        size: 13.5,
                        color: EncoreColors.white(0.3),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (matches.isNotEmpty)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final m in matches)
                  Tap(
                    onTap: () => _add(m),
                    radius: 999,
                    color: EncoreColors.white(0.06),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 4,
                        children: [
                          AppIcon(
                            TablerIcons.plus,
                            size: 11,
                            color: EncoreColors.white(0.5),
                          ),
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
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// A comma typed into the box adds the value instead of being typed.
class _CommaCommits extends TextInputFormatter {
  _CommaCommits(this.commit);

  final VoidCallback commit;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue old,
    TextEditingValue next,
  ) {
    if (!next.text.contains(',')) return next;
    WidgetsBinding.instance.addPostFrameCallback((_) => commit());
    return next;
  }
}

/// A picked value with a × to remove it.
class _ValueChip extends StatelessWidget {
  const _ValueChip({
    required this.label,
    required this.tooltip,
    required this.onRemove,
  });

  final String label;
  final String tooltip;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsetsDirectional.only(start: 10, end: 2),
    decoration: BoxDecoration(
      color: EncoreColors.amber.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: EncoreText.sans(size: 12.5, color: EncoreColors.amber),
        ),
        Tooltip(
          message: tooltip,
          child: Tap(
            onTap: onRemove,
            radius: 999,
            child: const Padding(
              padding: EdgeInsets.all(6),
              child: AppIcon(
                TablerIcons.x,
                size: 11,
                color: EncoreColors.amber,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
