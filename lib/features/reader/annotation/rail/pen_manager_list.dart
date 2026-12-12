import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import 'pen_rack.dart';
import 'tool_settings.dart';

void _hold(int i) => ToolSettings.shared.set(() => ToolSettings.shared.pen = i);

/// The pen manager's list of saved pens: each with its silhouette, name,
/// size and ends; tap one to put it in hand (and edit it), drag its grip
/// to move it on the rail. New pen at the end adds a copy of the one in
/// hand.
class PenList extends StatelessWidget {
  const PenList({required this.session, super.key});

  final AnnotationSession session;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toString();
    final pens = AnnotationSession.presets;
    final hand = AnnotationSession.penIndex;
    return ReorderableListView(
      shrinkWrap: true,
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      proxyDecorator: (child, _, _) =>
          Material(color: Colors.transparent, child: child),
      onReorderItem: session.movePen,
      footer: _Row(
        label: l10n.penNew,
        onTap: session.addPen,
        leading: SizedBox(
          width: 22 + PenSilhouette.size.width,
          child: AppIcon(
            TablerIcons.plus,
            size: 16,
            color: EncoreColors.textTertiary,
          ),
        ),
        title: Text(
          l10n.penNew,
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textTertiary,
          ),
        ),
      ),
      children: [
        for (final (i, p) in pens.indexed)
          _Row(
            key: ObjectKey(p),
            label: p.name,
            selected: i == hand,
            onTap: () => _hold(i),
            leading: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ReorderableDragStartListener(
                  index: i,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.grab,
                    child: SizedBox(
                      width: 18,
                      height: 36,
                      child: AppIcon(
                        TablerIcons.grip_vertical,
                        size: 14,
                        color: EncoreColors.iconFaint,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                PenSilhouette(pen: p, lit: i == hand),
              ],
            ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    weight: FontWeight.w500,
                    color: i == hand ? EncoreColors.amber : Colors.white,
                  ),
                ),
                Text(
                  l10n.penListSummary(
                    NumberFormat('0.#', locale).format(p.width),
                    p.end.label(l10n),
                  ),
                  style: EncoreText.sans(
                    size: TextSize.caption,
                    color: EncoreColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// One line of [PenList].
class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.onTap,
    required this.leading,
    required this.title,
    this.selected = false,
    super.key,
  });

  final String label;
  final VoidCallback onTap;
  final Widget leading;
  final Widget title;
  final bool selected;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 2),
    child: Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Tap(
        radius: 10,
        onTap: onTap,
        color: selected
            ? EncoreColors.amber.withValues(alpha: 0.16)
            : Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Row(
              children: [
                leading,
                const SizedBox(width: 8),
                Expanded(child: title),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// The saved pens as a row of chips, for the pen manager in a narrow
/// window: tap one to put it in hand; + adds a pen.
class PenChips extends StatelessWidget {
  const PenChips({required this.session, super.key});

  final AnnotationSession session;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final hand = AnnotationSession.penIndex;
    Widget chip({
      required String label,
      required VoidCallback onTap,
      required Widget child,
      bool selected = false,
    }) => Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        child: Tap(
          radius: 10,
          onTap: onTap,
          color: selected
              ? EncoreColors.amber.withValues(alpha: 0.16)
              : EncoreColors.fill,
          child: SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: child,
            ),
          ),
        ),
      ),
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          for (final (i, p) in AnnotationSession.presets.indexed)
            chip(
              label: p.name,
              selected: i == hand,
              onTap: () => _hold(i),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PenSilhouette(pen: p, lit: i == hand),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 96),
                    child: Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(
                        size: TextSize.footnote,
                        color: i == hand ? EncoreColors.amber : Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          chip(
            label: l10n.penNew,
            onTap: session.addPen,
            child: AppIcon(
              TablerIcons.plus,
              size: 16,
              color: EncoreColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
