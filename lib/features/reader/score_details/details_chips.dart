import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'details_property_parts.dart';

/// A list field (composers, genres, tags) as chips: tap a chip's ✕ to
/// take it out, Add to type new ones (commas split them), saved on Enter
/// or leaving the field. [accent] tints the chips amber.
class DetailsChips extends StatefulWidget {
  const DetailsChips({
    required this.label,
    required this.values,
    required this.onChanged,
    this.accent = false,
    super.key,
  });

  final String label;
  final List<String> values;
  final ValueChanged<List<String>> onChanged;
  final bool accent;

  @override
  State<DetailsChips> createState() => _DetailsChipsState();
}

class _DetailsChipsState extends State<DetailsChips> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _commit(close: true);
    });
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _commit({bool close = false}) {
    final added = [
      for (final t in _text.text.split(','))
        if (t.trim().isNotEmpty && !widget.values.contains(t.trim())) t.trim(),
    ];
    _text.clear();
    if (added.isNotEmpty) widget.onChanged([...widget.values, ...added]);
    if (close && mounted) setState(() => _adding = false);
  }

  void _remove(String v) => widget.onChanged([...widget.values]..remove(v));

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        DetailsFieldLabel(widget.label),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final v in widget.values) _chip(v),
            if (_adding) _field() else _addButton(),
          ],
        ),
      ],
    );
  }

  Widget _chip(String v) {
    final fg = widget.accent ? EncoreColors.amber : Colors.white;
    return Container(
      height: 32,
      padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
      decoration: BoxDecoration(
        color: widget.accent
            ? EncoreColors.amber.withValues(alpha: 0.16)
            : EncoreColors.white(0.07),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 2,
        children: [
          Text(v, style: EncoreText.sans(size: 12.5, color: fg)),
          Tap(
            onTap: () => _remove(v),
            radius: 12,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: AppIcon(
                TablerIcons.x,
                size: 11,
                color: fg.withValues(alpha: 0.6),
              ),
            ),
          ),
        ],
      ),
    );
  }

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
    width: 140,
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
      onSubmitted: (_) {
        _commit();
        _focus.requestFocus();
      },
      cursorColor: EncoreColors.amber,
      style: EncoreText.sans(size: 12.5),
      decoration: InputDecoration.collapsed(
        hintText: widget.label,
        hintStyle: EncoreText.sans(size: 12.5, color: EncoreColors.white(0.3)),
      ),
    ),
  );
}
