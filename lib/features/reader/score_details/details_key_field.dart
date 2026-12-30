import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'details_property_parts.dart';
import 'saved_field.dart';

/// Tonics of the major keys, C to B, as usually spelt.
const _majors = [
  'C',
  'D♭',
  'D',
  'E♭',
  'E',
  'F',
  'F♯',
  'G',
  'A♭',
  'A',
  'B♭',
  'B',
];

/// Tonics of the minor keys, C to B, as usually spelt.
const _minors = [
  'C',
  'C♯',
  'D',
  'E♭',
  'E',
  'F',
  'F♯',
  'G',
  'G♯',
  'A',
  'B♭',
  'B',
];

/// The Key tile's value: tap it to pick a major or minor key from a grid,
/// clear it, or choose Other… to type any key ("D Dorian"). Changes come
/// back through [onChanged] (empty for no key). [inRow]: at the end of a
/// [DetailsRow] instead of in a tile.
class DetailsKeyField extends StatefulWidget {
  const DetailsKeyField({
    required this.value,
    required this.onChanged,
    this.inRow = false,
    super.key,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final bool inRow;

  @override
  State<DetailsKeyField> createState() => _DetailsKeyFieldState();
}

class _DetailsKeyFieldState extends State<DetailsKeyField> {
  final _menu = MenuController();
  bool _typing = false;

  void _pick(String v) {
    _menu.close();
    if (v != widget.value) widget.onChanged(v);
  }

  void _other() {
    _menu.close();
    setState(() => _typing = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return MenuAnchor(
      controller: _menu,
      alignmentOffset: const Offset(-14, 10),
      style: MenuStyle(
        backgroundColor: const WidgetStatePropertyAll(EncoreColors.ink),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(14)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: EncoreColors.border),
          ),
        ),
      ),
      menuChildren: [
        _KeyGrid(
          value: widget.value,
          onPick: _pick,
          onOther: _other,
          l10n: l10n,
        ),
      ],
      child: _typing ? _field() : _shown(l10n),
    );
  }

  Widget _field() => SavedField(
    initial: widget.value,
    size: widget.inRow ? TextSize.body : 17,
    textAlign: widget.inRow ? TextAlign.end : TextAlign.start,
    padding: widget.inRow ? DetailsRow.valuePadding : EdgeInsets.zero,
    autofocus: true,
    onSave: (v) => widget.onChanged(v.trim()),
    onEnd: () {
      if (mounted) setState(() => _typing = false);
    },
  );

  Widget _shown(AppLocalizations l10n) {
    final empty = widget.value.trim().isEmpty;
    final text = Text(
      empty ? l10n.detailsFieldEmpty : widget.value,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: EncoreText.sans(
        size: widget.inRow ? TextSize.body : TextSize.title,
        color: empty ? EncoreColors.iconFaint : EncoreColors.textPrimary,
      ),
    );
    final chevron = AppIcon(
      TablerIcons.chevron_down,
      size: 14,
      color: EncoreColors.textMuted,
    );
    return Semantics(
      button: true,
      child: Tap(
        onTap: () => _menu.isOpen ? _menu.close() : _menu.open(),
        radius: 6,
        child: widget.inRow
            ? Padding(
                padding: DetailsRow.valuePadding,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  spacing: 6,
                  children: [
                    Flexible(child: text),
                    chevron,
                  ],
                ),
              )
            : Row(
                children: [
                  Expanded(child: text),
                  chevron,
                ],
              ),
      ),
    );
  }
}

/// The picker: the major keys, then the minor keys, six to a row, the
/// current one amber; under them No key and Other….
class _KeyGrid extends StatelessWidget {
  const _KeyGrid({
    required this.value,
    required this.onPick,
    required this.onOther,
    required this.l10n,
  });

  final String value;
  final ValueChanged<String> onPick;
  final VoidCallback onOther;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) => SizedBox(
    // Narrower on the smallest phones, with the menu's edges.
    width: math.min(6 * 46 + 5 * 6, MediaQuery.widthOf(context) - 48),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _group(l10n.detailsKeysMajor, _majors, l10n.detailsKeyMajor),
        const SizedBox(height: 12),
        _group(l10n.detailsKeysMinor, _minors, l10n.detailsKeyMinor),
        const SizedBox(height: 14),
        Row(
          spacing: 6,
          children: [
            Expanded(
              child: _Cell(
                label: l10n.detailsKeyNone,
                on: false,
                onTap: () => onPick(''),
              ),
            ),
            Expanded(
              child: _Cell(
                label: l10n.detailsKeyOther,
                on: value.trim().isNotEmpty && !_listed,
                onTap: onOther,
              ),
            ),
          ],
        ),
      ],
    ),
  );

  bool get _listed =>
      _majors.any((n) => l10n.detailsKeyMajor(n) == value) ||
      _minors.any((n) => l10n.detailsKeyMinor(n) == value);

  Widget _group(
    String title,
    List<String> notes,
    String Function(String) key,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      Text(
        title.toUpperCase(),
        style: EncoreText.label(color: EncoreColors.textTertiary),
      ),
      for (var row = 0; row < notes.length; row += 6)
        Row(
          spacing: 6,
          children: [
            for (final n in notes.sublist(row, row + 6))
              Expanded(
                child: _Cell(
                  label: n,
                  on: key(n) == value,
                  onTap: () => onPick(key(n)),
                ),
              ),
          ],
        ),
    ],
  );
}

class _Cell extends StatelessWidget {
  const _Cell({required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: on,
    child: Tap(
      onTap: onTap,
      radius: 9,
      color: on
          ? EncoreColors.amber.withValues(alpha: 0.18)
          : EncoreColors.fill,
      child: Container(
        height: 36,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: EncoreText.sans(
            size: TextSize.callout,
            weight: on ? FontWeight.w600 : FontWeight.w500,
            color: on ? EncoreColors.amber : EncoreColors.textPrimary,
          ),
        ),
      ),
    ),
  );
}
