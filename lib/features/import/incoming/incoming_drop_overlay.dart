import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import 'incoming_files.dart';

/// Says "Drop to import" over the whole window while files are dragged
/// over it from another app. [child] keeps its state and its touches.
class IncomingDropOverlay extends StatelessWidget {
  const IncomingDropOverlay({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      child,
      ValueListenableBuilder(
        valueListenable: IncomingFiles.shared.dragging,
        builder: (context, dragging, _) =>
            dragging ? const _DropHint() : const SizedBox.shrink(),
      ),
    ],
  );
}

class _DropHint extends StatelessWidget {
  const _DropHint();

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Material(
      color: EncoreColors.scrim,
      child: Container(
        margin: const EdgeInsets.all(16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: EncoreColors.amber, width: 2),
        ),
        child: Text(
          context.l10n.importDropHere,
          textAlign: TextAlign.center,
          style: EncoreText.sans(size: TextSize.title, weight: FontWeight.w600),
        ),
      ),
    ),
  );
}
