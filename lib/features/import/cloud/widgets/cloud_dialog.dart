import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';

/// Shows [child] in a frosted dialog no larger than [maxWidth] by
/// [maxHeight] (smaller windows and the keyboard shrink it).
/// A tap outside closes it, unless not [barrierDismissible].
Future<T?> showCloudDialog<T>(
  BuildContext context, {
  required Widget child,
  double maxWidth = 420,
  double maxHeight = 560,
  bool barrierDismissible = true,
}) => showDialog<T>(
  context: context,
  barrierDismissible: barrierDismissible,
  barrierColor: EncoreColors.scrim,
  builder: (context) => Dialog(
    backgroundColor: Colors.transparent,
    elevation: 0,
    insetPadding: const EdgeInsets.all(24),
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
      child: FrostedPanel(padding: const EdgeInsets.all(16), child: child),
    ),
  ),
);

/// A cloud dialog's title.
class CloudDialogTitle extends StatelessWidget {
  const CloudDialogTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: EncoreText.serif(size: TextSize.title),
  );
}

/// A failure in a cloud dialog, in rose.
class CloudErrorText extends StatelessWidget {
  const CloudErrorText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: EncoreText.sans(size: TextSize.footnote, color: EncoreColors.rose),
  );
}
