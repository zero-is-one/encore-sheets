import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../logbook_models.dart';

/// Stands in for a day's entry while it's corrected: its minutes (or views)
/// to type or step, Remove, Cancel and Save.
class EntryEditor extends StatefulWidget {
  const EntryEditor({
    required this.entry,
    required this.measure,
    required this.onSave,
    required this.onRemove,
    required this.onCancel,
    super.key,
  });

  final PlayEntry entry;

  /// What is corrected: the minutes or the views.
  final LogbookMeasure measure;
  final ValueChanged<int> onSave;
  final VoidCallback onRemove;
  final VoidCallback onCancel;

  @override
  State<EntryEditor> createState() => _EntryEditorState();
}

class _EntryEditorState extends State<EntryEditor> {
  bool get _time => widget.measure == LogbookMeasure.time;

  /// A day has no more minutes than this.
  int get _max => _time ? 24 * 60 : 9999;
  int get _step => _time ? 5 : 1;

  late final _text = TextEditingController(
    text: '${widget.entry.amount(widget.measure)}',
  );

  int? get _value => int.tryParse(_text.text)?.clamp(0, _max);

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _by(int step) => _text.text = '${((_value ?? 0) + step).clamp(0, _max)}';

  void _save() {
    if (_value case final v?) widget.onSave(v);
  }

  Widget _stepButton(IconData icon, String tooltip, int by) {
    final now = _value ?? 0;
    final can = by < 0 ? now > 0 : now < _max;
    return RoundIconButton(
      icon: icon,
      tooltip: tooltip,
      size: 36,
      background: EncoreColors.fillRaised,
      foreground: can ? Colors.white : EncoreColors.disabledText,
      onTap: can ? () => _by(by) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final unit = _time ? l10n.logbookEditMinutes : l10n.logbookViews;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: EncoreColors.fillFaint,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.entry.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(size: TextSize.body),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _stepButton(TablerIcons.minus, l10n.logbookEditLess, -_step),
              const SizedBox(width: 6),
              SizedBox(width: 72, child: _field(unit)),
              const SizedBox(width: 6),
              _stepButton(TablerIcons.plus, l10n.logbookEditMore, _step),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  unit,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textTertiary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            overflowAlignment: OverflowBarAlignment.end,
            children: [
              _action(l10n.commonRemove, EncoreColors.rose, widget.onRemove),
              _action(l10n.commonCancel, Colors.white, widget.onCancel),
              _action(
                l10n.commonSave,
                EncoreColors.amber,
                _value == null ? null : _save,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _action(String label, Color color, VoidCallback? onTap) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(minimumSize: const Size(56, 44)),
    child: Text(
      label,
      style: EncoreText.sans(
        size: TextSize.callout,
        weight: FontWeight.w600,
        color: onTap == null ? EncoreColors.disabledText : color,
      ),
    ),
  );

  Widget _field(String unit) => Semantics(
    label: unit,
    child: TextField(
      controller: _text,
      onTap: () => _text.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _text.text.length,
      ),
      onSubmitted: (_) => _save(),
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(4),
      ],
      textAlign: TextAlign.center,
      cursorColor: EncoreColors.amber,
      style: EncoreText.sans(size: TextSize.body, weight: FontWeight.w600),
      decoration: InputDecoration(
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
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
