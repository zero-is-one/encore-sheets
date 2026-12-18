import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../page_choice.dart';
import 'text_segmented.dart';

/// Which pages to print or share: All pages, This page (when one is open)
/// or From–to, which shows the two page numbers to set.
class PagesRow extends StatelessWidget {
  const PagesRow({required this.choice, required this.onChanged, super.key});

  final PageChoice choice;
  final ValueChanged<PageChoice> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final open = choice.open;
    final modes = [
      (PagesMode.all, l10n.sharePagesAll),
      if (open != null)
        (
          PagesMode.open,
          open.from == open.to ? l10n.sharePagesThis : l10n.sharePagesThese,
        ),
      (PagesMode.range, l10n.sharePagesRange),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextSegmented(
          options: [for (final (_, label) in modes) label],
          selected: modes.indexWhere((m) => m.$1 == choice.mode),
          onSelect: (i) => onChanged(choice.withMode(modes[i].$1)),
        ),
        if (choice.mode == PagesMode.range) ...[
          const SizedBox(height: 8),
          // One under the other where there isn't room for both.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            runSpacing: 4,
            children: [
              _PageStepper(
                key: const ValueKey('from'),
                label: l10n.sharePagesFrom,
                choice: choice,
                value: (c) => c.from,
                set: (c, n) => c.withFrom(n),
                onChanged: onChanged,
              ),
              _PageStepper(
                key: const ValueKey('to'),
                label: l10n.sharePagesTo,
                choice: choice,
                value: (c) => c.to,
                set: (c, n) => c.withTo(n),
                onChanged: onChanged,
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// One end of From–to: its page number between − and +. The number can be
/// typed too, and counts as it is typed.
class _PageStepper extends StatefulWidget {
  const _PageStepper({
    required this.label,
    required this.choice,
    required this.value,
    required this.set,
    required this.onChanged,
    super.key,
  });

  final String label;
  final PageChoice choice;

  /// This end's page number in a choice, and a choice with it set.
  final int Function(PageChoice choice) value;
  final PageChoice Function(PageChoice choice, int page) set;
  final ValueChanged<PageChoice> onChanged;

  @override
  State<_PageStepper> createState() => _PageStepperState();
}

class _PageStepperState extends State<_PageStepper> {
  late final _text = TextEditingController(text: '$_value');
  final _focus = FocusNode();

  /// The choice before typing began. Each keystroke starts from it again,
  /// so the 1 on the way to 120 doesn't drag the other end to page 1.
  PageChoice? _before;

  int get _value => widget.value(widget.choice);

  @override
  void initState() {
    super.initState();
    _focus.addListener(_focusChanged);
  }

  @override
  void didUpdateWidget(_PageStepper old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus) _showValue(_value);
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _focusChanged() {
    if (_focus.hasFocus) {
      _before = widget.choice;
    } else {
      _before = null;
      // Emptied, or past the end: back to the page that counts.
      _showValue(_value);
    }
  }

  void _showValue(int value) {
    if (_text.text != '$value') _text.text = '$value';
  }

  void _selectAll() => _text.selection = TextSelection(
    baseOffset: 0,
    extentOffset: _text.text.length,
  );

  void _typed(String text) {
    final before = _before ?? widget.choice;
    final n = int.tryParse(text);
    widget.onChanged(n == null ? before : widget.set(before, n));
  }

  void _step(int by) {
    final next = widget.set(widget.choice, _value + by);
    if (_focus.hasFocus) _before = next;
    _showValue(widget.value(next));
    widget.onChanged(next);
  }

  Widget _button(IconData icon, String tooltip, int by) {
    final to = _value + by;
    final can = to >= 1 && to <= widget.choice.count;
    return RoundIconButton(
      icon: icon,
      tooltip: tooltip,
      size: 32,
      background: EncoreColors.fillRaised,
      foreground: can ? Colors.white : EncoreColors.disabledText,
      onTap: can ? () => _step(by) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SizedBox(
      height: 44,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(
                size: TextSize.footnote,
                color: EncoreColors.textTertiary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          _button(
            TablerIcons.minus,
            l10n.bookmarkStepEarlier(widget.label),
            -1,
          ),
          const SizedBox(width: 4),
          SizedBox(width: 52, child: _field()),
          const SizedBox(width: 4),
          _button(TablerIcons.plus, l10n.bookmarkStepLater(widget.label), 1),
        ],
      ),
    );
  }

  Widget _field() => Semantics(
    label: widget.label,
    child: TextField(
      controller: _text,
      focusNode: _focus,
      onTap: _selectAll,
      onChanged: _typed,
      onSubmitted: (_) => _focus.unfocus(),
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter('${widget.choice.count}'.length),
      ],
      textAlign: TextAlign.center,
      cursorColor: EncoreColors.amber,
      style: EncoreText.sans(size: TextSize.body, weight: FontWeight.w600),
      decoration: InputDecoration(
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        filled: true,
        fillColor: EncoreColors.fill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide.none,
        ),
      ),
    ),
  );
}
