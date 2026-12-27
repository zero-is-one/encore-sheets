import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../page_choice.dart';

/// The first and last page of a range, each a number to type or to step
/// with − and +.
class PageFields extends StatelessWidget {
  const PageFields({required this.choice, required this.onChanged, super.key});

  final PageChoice choice;
  final ValueChanged<PageChoice> onChanged;

  /// Narrower than this, one goes under the other.
  static const _sideBySide = 300.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final from = _PageStepper(
      key: const ValueKey('from'),
      label: l10n.sharePagesFrom,
      choice: choice,
      value: (c) => c.from,
      set: (c, n) => c.withFrom(n),
      onChanged: onChanged,
    );
    final to = _PageStepper(
      key: const ValueKey('to'),
      label: l10n.sharePagesTo,
      choice: choice,
      value: (c) => c.to,
      set: (c, n) => c.withTo(n),
      onChanged: onChanged,
    );
    final between = Text(
      l10n.sharePagesBetween,
      style: EncoreText.sans(
        size: TextSize.body,
        color: EncoreColors.textMuted,
      ),
    );
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth < _sideBySide
          ? Column(spacing: 6, children: [from, between, to])
          : Row(
              spacing: 12,
              children: [
                Expanded(child: from),
                between,
                Expanded(child: to),
              ],
            ),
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
    return SizedBox(
      width: 42,
      height: 46,
      child: Tap(
        radius: 11,
        tooltip: tooltip,
        onTap: can ? () => _step(by) : null,
        child: Center(
          child: AppIcon(
            icon,
            size: 13,
            color: can ? Colors.white : EncoreColors.disabledText,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: _focus,
      builder: (context, field) => Container(
        height: 48,
        decoration: BoxDecoration(
          color: EncoreColors.night,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _focus.hasFocus ? Colors.white : EncoreColors.border,
          ),
        ),
        child: Row(
          children: [
            _button(
              TablerIcons.minus,
              l10n.bookmarkStepEarlier(widget.label),
              -1,
            ),
            Expanded(child: field!),
            _button(TablerIcons.plus, l10n.bookmarkStepLater(widget.label), 1),
          ],
        ),
      ),
      child: _field(),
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
      style: EncoreText.sans(size: TextSize.subhead, weight: FontWeight.w600),
      decoration: const InputDecoration(
        isDense: true,
        contentPadding: EdgeInsets.symmetric(vertical: 8),
        border: InputBorder.none,
      ),
    ),
  );
}
