import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Floating action bar shown in select mode.
class SelectionBar extends StatelessWidget {
  const SelectionBar({
    required this.count,
    required this.onAddTo,
    required this.onDone,
    super.key,
  });

  final int count;
  final ValueChanged<Rect> onAddTo;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    Widget action(
      FaIconData icon,
      String label, {
      Color? iconColor,
      Color? color,
    }) => SizedBox(
      height: 40,
      child: Tap(
        onTap: () {},
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Fa(
                icon,
                size: 12,
                color: iconColor ?? color ?? EncoreColors.white(0.6),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: EncoreText.sans(size: 13, color: color ?? Colors.white),
              ),
            ],
          ),
        ),
      ),
    );

    return FrostedPanel(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                '$count selected',
                style: EncoreText.sans(size: 13, weight: FontWeight.w600),
              ),
            ),
            Container(width: 1, height: 28, color: EncoreColors.white(0.1)),
            Builder(
              builder: (ctx) => GestureDetector(
                onTap: () {
                  final box = ctx.findRenderObject()! as RenderBox;
                  onAddTo(box.localToGlobal(Offset.zero) & box.size);
                },
                child: AbsorbPointer(
                  child: action(
                    FontAwesomeIcons.listOl,
                    'Add to setlist',
                    iconColor: EncoreColors.amber,
                  ),
                ),
              ),
            ),
            action(FontAwesomeIcons.tag, 'Tag'),
            action(FontAwesomeIcons.arrowUpFromBracket, 'Share'),
            action(
              FontAwesomeIcons.trashCan,
              'Delete',
              color: EncoreColors.rose,
            ),
            SizedBox(
              height: 40,
              child: Tap(
                onTap: onDone,
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Center(
                    child: Text(
                      'Done',
                      style: EncoreText.sans(
                        size: 13,
                        weight: FontWeight.w600,
                        color: EncoreColors.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
