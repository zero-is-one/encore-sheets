import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// "Apply to" at the foot of the Display card: copy this score's display
/// options to every score in the open setlist ([onSetlist], hidden outside
/// a setlist) or to every score ([onAll], which asks first: scores with
/// their own options lose them).
class ApplyRow extends StatefulWidget {
  const ApplyRow({required this.onAll, this.onSetlist, super.key});

  final VoidCallback onAll;
  final VoidCallback? onSetlist;

  @override
  State<ApplyRow> createState() => _ApplyRowState();
}

class _ApplyRowState extends State<ApplyRow> {
  /// Asking whether to apply to every score.
  bool _asking = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final hint = EncoreText.sans(size: 12.5, color: EncoreColors.white(0.6));
    if (_asking) {
      return Row(
        spacing: 8,
        children: [
          Expanded(child: Text(l10n.displayApplyAllAsk, style: hint)),
          SoftButton(
            label: l10n.commonCancel,
            height: 34,
            fontSize: 13,
            onTap: () => setState(() => _asking = false),
          ),
          AmberButton(
            label: l10n.displayApply,
            height: 34,
            fontSize: 13,
            onTap: () {
              setState(() => _asking = false);
              widget.onAll();
            },
          ),
        ],
      );
    }
    return Row(
      spacing: 8,
      children: [
        Expanded(child: Text(l10n.displayApplyTo, style: hint)),
        if (widget.onSetlist case final onSetlist?)
          SoftButton(
            label: l10n.displayApplySetlist,
            height: 34,
            fontSize: 13,
            onTap: onSetlist,
          ),
        SoftButton(
          label: l10n.displayApplyAll,
          height: 34,
          fontSize: 13,
          onTap: () => setState(() => _asking = true),
        ),
      ],
    );
  }
}
