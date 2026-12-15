import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../face/face_actions.dart';
import 'app_prefs.dart';

/// Tapping [child] opens a menu of Nothing and every reader action offered
/// on this device; [onPick] gets the choice (null: Nothing).
class ReaderActionMenu extends StatelessWidget {
  const ReaderActionMenu({
    required this.value,
    required this.tooltip,
    required this.onPick,
    required this.child,
    super.key,
  });

  final ReaderAction? value;
  final String tooltip;
  final ValueChanged<ReaderAction?> onPick;
  final Widget child;

  /// [a]'s name, or Nothing.
  static String labelOf(ReaderAction? a, AppLocalizations l10n) =>
      a?.label(l10n) ?? l10n.faceDoesNothing;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // A menu can't pick null (that's a dismissal), so items carry the
    // action's index, and -1 for Nothing.
    PopupMenuItem<int> item(ReaderAction? a) => PopupMenuItem(
      value: a?.index ?? -1,
      height: 40,
      child: Text(
        labelOf(a, l10n),
        style: EncoreText.sans(
          size: TextSize.callout,
          color: a == value ? EncoreColors.amber : Colors.white,
        ),
      ),
    );
    return PopupMenuButton<int>(
      tooltip: tooltip,
      color: EncoreColors.ink,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: EncoreColors.border),
      ),
      onSelected: (i) => onPick(i < 0 ? null : ReaderAction.values[i]),
      itemBuilder: (_) => [
        item(null),
        for (final a in offeredReaderActions) item(a),
      ],
      child: child,
    );
  }
}
