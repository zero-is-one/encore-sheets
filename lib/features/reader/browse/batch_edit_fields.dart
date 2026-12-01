import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// One row of the batch Edit details panel, styled like the score details'
/// Properties rows: icon, label, the editor, then an optional [trailing].
class BatchField extends StatelessWidget {
  const BatchField({
    required this.icon,
    required this.label,
    required this.child,
    this.trailing,
    super.key,
  });

  final IconData icon;
  final String label;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Container(
    height: 48,
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: EncoreColors.white(0.07))),
    ),
    child: Row(
      children: [
        SizedBox(
          width: 22,
          child: AppIcon(icon, size: 13, color: EncoreColors.white(0.55)),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 90,
          child: Text(
            label,
            style: EncoreText.sans(size: 13.5, weight: FontWeight.w500),
          ),
        ),
        Expanded(child: child),
        if (trailing case final trailing?) ...[
          const SizedBox(width: 8),
          trailing,
        ],
      ],
    ),
  );
}

/// Text editor of a [BatchField]: hints "Mixed" when the scores' values
/// differ, else [hint] (default "Add").
class BatchTextField extends StatelessWidget {
  const BatchTextField({
    required this.controller,
    required this.mixed,
    this.hint,
    super.key,
  });

  final TextEditingController controller;
  final bool mixed;
  final String? hint;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    cursorColor: EncoreColors.amber,
    style: EncoreText.sans(size: 13.5, color: EncoreColors.white(0.8)),
    decoration: InputDecoration.collapsed(
      hintText: mixed
          ? context.l10n.browseMixed
          : hint ?? context.l10n.commonAdd,
      hintStyle: EncoreText.sans(
        size: 13.5,
        color: EncoreColors.white(mixed ? 0.4 : 0.25),
      ),
    ),
  );
}

/// Tappable scale of [max] marks; tapping the current value clears it.
/// [mixed] (the scores differ, none tapped yet) adds a "Mixed" note.
class BatchScale extends StatelessWidget {
  const BatchScale({
    required this.value,
    required this.max,
    required this.mixed,
    required this.onChanged,
    required this.mark,
    super.key,
  });

  final int value;
  final int max;
  final bool mixed;
  final ValueChanged<int> onChanged;
  final Widget Function(bool on) mark;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 1; i <= max; i++)
        Tap(
          onTap: () => onChanged(value == i ? 0 : i),
          radius: 6,
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: mark(!mixed && i <= value),
          ),
        ),
      if (mixed) ...[
        const SizedBox(width: 8),
        Text(
          context.l10n.browseMixed,
          style: EncoreText.sans(size: 12.5, color: EncoreColors.white(0.4)),
        ),
      ],
    ],
  );
}

/// "Append" / "Replace" segmented choice for the batch Tags field.
class AppendToggle extends StatelessWidget {
  const AppendToggle({
    required this.append,
    required this.onChanged,
    super.key,
  });

  final bool append;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget segment(String label, bool value) {
      final on = append == value;
      return SizedBox(
        height: 28,
        child: Tap(
          onTap: () => onChanged(value),
          radius: 7,
          color: on ? Colors.white : Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Center(
              child: Text(
                label,
                style: EncoreText.sans(
                  size: 12,
                  weight: FontWeight.w500,
                  color: on ? EncoreColors.ink : EncoreColors.white(0.6),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: EncoreColors.white(0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: EncoreColors.white(0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          segment(context.l10n.browseTagsAppend, true),
          segment(context.l10n.browseTagsReplace, false),
        ],
      ),
    );
  }
}
