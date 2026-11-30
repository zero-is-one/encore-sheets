import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';

/// Short centered message such as "Last page"; ignores touches.
class ReaderToast extends StatelessWidget {
  const ReaderToast({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: EncoreColors.ink.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            message,
            style: EncoreText.sans(size: 12, weight: FontWeight.w500),
          ),
        ),
      ),
    );
  }
}
