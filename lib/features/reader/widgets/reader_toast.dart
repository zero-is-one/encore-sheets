import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';

/// Short centered message such as "Last page"; ignores touches. [large]
/// draws it 1.3× (the Large size), for the score/setlist edge messages.
/// Screen readers announce it (a live region).
class ReaderToast extends StatelessWidget {
  const ReaderToast({required this.message, this.large = false, super.key});

  final String message;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final k = large ? 1.3 : 1.0;
    return IgnorePointer(
      child: Center(
        child: Semantics(
          liveRegion: true,
          container: true,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 16 * k, vertical: 8 * k),
            decoration: BoxDecoration(
              color: EncoreColors.ink.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(20 * k),
            ),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: EncoreText.sans(size: 12 * k, weight: FontWeight.w500),
            ),
          ),
        ),
      ),
    );
  }
}
