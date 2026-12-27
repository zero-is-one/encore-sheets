import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/motion.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../../core/widgets/encore_widgets.dart';

/// One choice on the Share card: its [label] and what's chosen, [value]. A
/// tap opens the menu made by [menu] over the card, under the value.
class ShareLine extends StatefulWidget {
  const ShareLine({
    required this.label,
    required this.value,
    required this.menu,
    this.menuWidth = 230,
    super.key,
  });

  final String label;
  final String value;
  final double menuWidth;

  /// The rows of the menu ([ShareChoiceRow], [ShareSwitchRow]). One that
  /// stays open as its rows are tapped builds itself again.
  final WidgetBuilder menu;

  @override
  State<ShareLine> createState() => _ShareLineState();
}

class _ShareLineState extends State<ShareLine> {
  bool _open = false;

  Future<void> _show() async {
    setState(() => _open = true);
    await _showMenu(
      context,
      label: widget.label,
      width: widget.menuWidth,
      builder: widget.menu,
    );
    if (mounted) setState(() => _open = false);
  }

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      expanded: _open,
      child: Tap(
        radius: 10,
        onTap: _show,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                Expanded(
                  child: Text(
                    widget.label,
                    style: EncoreText.sans(
                      size: TextSize.subhead,
                      color: EncoreColors.textTertiary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: box.maxWidth * 0.68),
                  child: _value(),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _value() => AnimatedContainer(
    duration: motion(context, const Duration(milliseconds: 100)),
    padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 10, 8),
    decoration: BoxDecoration(
      color: _open ? EncoreColors.fillActive : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            widget.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(
              size: TextSize.subhead,
              weight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 8),
        AppIcon(
          TablerIcons.chevron_down,
          size: 13,
          color: EncoreColors.textMuted,
        ),
      ],
    ),
  );
}

/// Shows a menu [width] wide under the end of [line], over everything, kept
/// on screen. It closes on a tap beside it, on Escape, or when a row pops
/// it.
Future<void> _showMenu(
  BuildContext line, {
  required String label,
  required double width,
  required WidgetBuilder builder,
}) {
  final navigator = Navigator.of(line, rootNavigator: true);
  final box = line.findRenderObject()! as RenderBox;
  final at =
      box.localToGlobal(
        Offset.zero,
        ancestor: navigator.context.findRenderObject(),
      ) &
      box.size;
  final ltr = Directionality.of(line) == TextDirection.ltr;
  return showGeneralDialog<void>(
    context: line,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(line).modalBarrierDismissLabel,
    barrierColor: Colors.transparent,
    transitionDuration: motion(line, const Duration(milliseconds: 120)),
    transitionBuilder: (_, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
    pageBuilder: (context, _, _) => CustomSingleChildLayout(
      delegate: _UnderLine(at, width, ltr: ltr),
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: label,
        child: Material(
          color: EncoreColors.ink,
          elevation: 12,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: EncoreColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Builder(builder: builder),
        ),
      ),
    ),
  );
}

/// Puts a menu just under the line [at], its end past the line's. With too
/// little room there it moves up over it.
class _UnderLine extends SingleChildLayoutDelegate {
  const _UnderLine(this.at, this.width, {required this.ltr});

  final Rect at;
  final double width;
  final bool ltr;

  static const _margin = 8.0;

  /// How far it goes past the line's end.
  static const _past = 10.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints box) => BoxConstraints(
    minWidth: math.min(width, box.maxWidth - 2 * _margin),
    maxWidth: math.min(width, box.maxWidth - 2 * _margin),
    maxHeight: math.max(0, box.maxHeight - 2 * _margin),
  );

  @override
  Offset getPositionForChild(Size all, Size menu) {
    double inside(double at, double room) =>
        at.clamp(_margin, math.max(_margin, room - _margin));
    return Offset(
      inside(
        ltr ? at.right + _past - menu.width : at.left - _past,
        all.width - menu.width,
      ),
      inside(at.bottom - 4, all.height - menu.height),
    );
  }

  @override
  bool shouldRelayout(_UnderLine old) =>
      old.at != at || old.width != width || old.ltr != ltr;
}

/// The [rows] of a menu, scrolling when there are many, under a row of
/// [quick] buttons that stay in place.
class ShareMenuList extends StatelessWidget {
  const ShareMenuList({required this.rows, this.quick = const [], super.key});

  final List<({String label, VoidCallback onTap})> quick;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (quick.isNotEmpty)
        Container(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: EncoreColors.divider)),
          ),
          child: Row(
            children: [
              for (final q in quick)
                Expanded(
                  child: Tap(
                    radius: 9,
                    onTap: q.onTap,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 40),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      alignment: Alignment.center,
                      child: Text(
                        q.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: EncoreText.sans(
                          size: TextSize.callout,
                          weight: FontWeight.w500,
                          color: EncoreColors.amber,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      Flexible(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: quick.isEmpty ? double.infinity : 276,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: rows,
            ),
          ),
        ),
      ),
    ],
  );
}

/// One of a menu's choices, brighter when it's the one [selected]. A tap
/// closes the menu and picks it. With an [icon] and a [detail] line it's a
/// tall row (the Format menu).
class ShareChoiceRow extends StatelessWidget {
  const ShareChoiceRow({
    required this.label,
    required this.selected,
    required this.onPick,
    this.icon,
    this.detail,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onPick;
  final IconData? icon;
  final String? detail;

  @override
  Widget build(BuildContext context) => Tap(
    radius: 9,
    minHit: 0,
    color: selected ? EncoreColors.fillActive : Colors.transparent,
    selected: selected,
    onTap: () {
      Navigator.of(context).pop();
      onPick();
    },
    child: Container(
      constraints: BoxConstraints(minHeight: icon == null ? 46 : 60),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          if (icon case final icon?) ...[
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected
                    ? EncoreColors.amber.withValues(alpha: 0.15)
                    : EncoreColors.fill,
                borderRadius: BorderRadius.circular(10),
              ),
              child: AppIcon(
                icon,
                size: 15,
                color: selected
                    ? EncoreColors.amber
                    : EncoreColors.textSecondary,
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: EncoreText.sans(
                    size: TextSize.body,
                    weight: selected ? FontWeight.w600 : FontWeight.w400,
                    color: selected ? Colors.white : EncoreColors.textSecondary,
                  ),
                ),
                if (detail case final detail?) _Detail(detail),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// The quiet line under a row's name.
class _Detail extends StatelessWidget {
  const _Detail(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 2),
    child: Text(
      text,
      style: EncoreText.sans(
        size: TextSize.footnote,
        color: EncoreColors.textMuted,
      ),
    ),
  );
}

/// One thing of a menu that can be on along with others; a tap switches it
/// and leaves the menu open.
class ShareSwitchRow extends StatelessWidget {
  const ShareSwitchRow({
    required this.label,
    required this.on,
    required this.onTap,
    this.detail,
    super.key,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;
  final String? detail;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      toggled: on,
      child: Tap(
        radius: 9,
        minHit: 0,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 46),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: EncoreText.sans(
                        size: TextSize.body,
                        color: EncoreColors.textPrimary,
                      ),
                    ),
                    if (detail case final detail?) _Detail(detail),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              EncoreSwitch(value: on, onTap: onTap, standalone: false),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The Markings menu's and Columns menu's words for how much is on.
String chosenOf(AppLocalizations l10n, int count, int total) => count == total
    ? l10n.shareAll
    : count == 0
    ? l10n.commonNone
    : l10n.shareChosen(count);
