import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/theme/tag_group_colors.dart';
import '../../../core/widgets/encore_widgets.dart';

/// A tag group's name and color as asked.
typedef TagGroupLook = ({String name, int color});

/// Asks for a tag group's name and color, starting from [name] and
/// [color]; null when cancelled or left without a name. [isNew] titles it
/// New tag group, else Edit tag group.
Future<TagGroupLook?> askTagGroup(
  BuildContext context, {
  required bool isNew,
  String name = '',
  int color = 0,
}) {
  final text = TextEditingController(text: name);
  var picked = color % tagGroupColors.length;
  return showDialog<TagGroupLook>(
    context: context,
    builder: (context) {
      final l10n = context.l10n;
      void done() {
        if (text.text.trim().isEmpty) return;
        Navigator.of(context).pop((name: text.text.trim(), color: picked));
      }

      return StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          backgroundColor: EncoreColors.ink,
          title: Text(
            isNew ? l10n.tagGroupsNewTitle : l10n.tagGroupsEditTitle,
            style: EncoreText.serif(size: 22),
          ),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: text,
                  autofocus: true,
                  style: EncoreText.sans(size: 15),
                  cursorColor: EncoreColors.amber,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(hintText: l10n.tagGroupsNameHint),
                  onSubmitted: (_) => done(),
                ),
                const SizedBox(height: 18),
                Text(
                  l10n.tagGroupsColor.toUpperCase(),
                  style: EncoreText.label(color: EncoreColors.white(0.45)),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final (i, c) in tagGroupColors.indexed)
                      _Swatch(
                        color: c,
                        on: i == picked,
                        onTap: () => setState(() => picked = i),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.commonCancel, style: EncoreText.sans(size: 14)),
            ),
            TextButton(
              onPressed: done,
              child: Text(
                isNew ? l10n.commonAdd : l10n.commonSave,
                style: EncoreText.sans(size: 14, color: EncoreColors.amber),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// One color to pick, ringed when [on]. 40 pt to tap.
class _Swatch extends StatelessWidget {
  const _Swatch({required this.color, required this.on, required this.onTap});

  final Color color;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 20,
    child: Container(
      width: 40,
      height: 40,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: on ? Colors.white : Colors.transparent,
          width: 2,
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: on
            ? const Center(
                child: AppIcon(
                  TablerIcons.check,
                  size: 13,
                  color: EncoreColors.ink,
                ),
              )
            : null,
      ),
    ),
  );
}
