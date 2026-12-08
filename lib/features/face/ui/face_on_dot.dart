import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';

/// The green dot on Face gestures in the Tools menu while they are on.
class FaceOnDot extends StatelessWidget {
  const FaceOnDot({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.overlayFaceGestures,
    child: Container(
      width: 8,
      height: 8,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: EncoreColors.emerald,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: EncoreColors.emerald.withValues(alpha: 0.35),
            spreadRadius: 2,
          ),
        ],
      ),
    ),
  );
}
