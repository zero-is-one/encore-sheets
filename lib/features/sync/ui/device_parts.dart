import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// The pairing code, digit by digit, as both screens show it.
class PairingCode extends StatelessWidget {
  const PairingCode(this.code, {super.key});

  final String code;

  @override
  Widget build(BuildContext context) => Semantics(
    label: code.split('').join(' '),
    child: ExcludeSemantics(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final d in code.split(''))
              Container(
                width: 44,
                height: 56,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: EncoreColors.night,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  d,
                  style: EncoreText.sans(
                    size: TextSize.display,
                    weight: FontWeight.w600,
                    color: EncoreColors.textPrimary,
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// A rounded card on the sync screen.
class SyncBox extends StatelessWidget {
  const SyncBox({required this.child, this.padding = 20, super.key});

  final Widget child;
  final double padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(padding),
    decoration: BoxDecoration(
      color: EncoreColors.ink,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: EncoreColors.divider),
    ),
    child: child,
  );
}

/// Says that Bluetooth is off or refused, and asks for it again.
class BluetoothOff extends StatelessWidget {
  const BluetoothOff({required this.onRetry, super.key});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          context.l10n.syncBluetoothOff,
          style: EncoreText.sans(
            size: TextSize.callout,
            color: EncoreColors.rose,
          ),
        ),
      ),
      const SizedBox(width: 12),
      SoftButton(label: context.l10n.commonRetry, height: 44, onTap: onRetry),
    ],
  );
}

/// A two- or three-way choice of labelled segments: as wide as they need,
/// or with [fill] sharing out the full width, their labels shrunk to fit.
class Segments<T> extends StatelessWidget {
  const Segments({
    required this.values,
    required this.value,
    required this.label,
    required this.onChanged,
    this.enabled = true,
    this.fill = false,
    super.key,
  });

  final List<T> values;
  final T value;
  final String Function(T) label;
  final ValueChanged<T> onChanged;
  final bool enabled;
  final bool fill;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: EncoreColors.ink,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: EncoreColors.divider),
    ),
    child: fill
        ? Row(
            children: [
              for (final v in values)
                Expanded(
                  child: _segment(
                    v,
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Center(
                        heightFactor: 1,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: _label(v),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          )
        // A second line rather than cut off in a narrow window.
        : Wrap(
            children: [
              for (final v in values)
                _segment(
                  v,
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Center(
                      widthFactor: 1,
                      heightFactor: 1,
                      child: _label(v),
                    ),
                  ),
                ),
            ],
          ),
  );

  Widget _segment(T v, Widget child) => Semantics(
    selected: v == value,
    button: true,
    child: Material(
      color: v == value ? const Color(0xFF2A2B32) : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: enabled ? () => onChanged(v) : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: 44, minWidth: fill ? 0 : 80),
          child: child,
        ),
      ),
    ),
  );

  Widget _label(T v) => Text(
    label(v),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: EncoreText.sans(
      size: TextSize.body,
      weight: v == value ? FontWeight.w600 : FontWeight.w400,
      color: enabled ? Colors.white : EncoreColors.textMuted,
    ),
  );
}
