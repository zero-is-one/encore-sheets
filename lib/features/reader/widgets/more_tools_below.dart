import 'package:flutter/gestures.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Wraps the Tools menu's list. While tools are hidden below its bottom
/// edge, the list fades out there under a "More tools" button that scrolls
/// on; both go away at the end of the list.
class MoreToolsBelow extends StatefulWidget {
  const MoreToolsBelow({
    required this.controller,
    required this.child,
    super.key,
  });

  /// The controller of the list in [child].
  final ScrollController controller;
  final Widget child;

  @override
  State<MoreToolsBelow> createState() => _MoreToolsBelowState();
}

class _MoreToolsBelowState extends State<MoreToolsBelow> {
  /// Less than this below the edge is only the pin hint and the padding,
  /// not a tool.
  static const _noTools = 40.0;

  bool _more = false;
  Drag? _drag;

  bool _update(ScrollMetrics metrics) {
    final more = metrics.extentAfter > _noTools;
    if (more != _more) setState(() => _more = more);
    return false;
  }

  /// Most of a screenful, so the last rows seen stay in sight.
  void _scrollOn() {
    final position = widget.controller.position;
    final to = (position.pixels + position.viewportDimension * 0.75).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      position.jumpTo(to);
    } else {
      position.animateTo(
        to,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) => _update(n.metrics),
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (n) => _update(n.metrics),
          child: Stack(
            children: [
              Positioned.fill(child: widget.child),
              if (_more) ...[
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 88,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            EncoreColors.ink.withValues(alpha: 0),
                            EncoreColors.ink,
                          ],
                          stops: const [0, 0.8],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 8,
                  child: Center(child: _button(context)),
                ),
              ],
            ],
          ),
        ),
      );

  /// The button lies over the list, so it hands drags and the mouse wheel
  /// on to it.
  Widget _button(BuildContext context) => Listener(
    onPointerSignal: (event) {
      if (event is! PointerScrollEvent) return;
      GestureBinding.instance.pointerSignalResolver.register(
        event,
        (_) => widget.controller.position.pointerScroll(event.scrollDelta.dy),
      );
    },
    child: GestureDetector(
      onVerticalDragStart: (d) =>
          _drag = widget.controller.position.drag(d, () => _drag = null),
      onVerticalDragUpdate: (d) => _drag?.update(d),
      onVerticalDragEnd: (d) => _drag?.end(d),
      onVerticalDragCancel: () => _drag?.cancel(),
      child: Tap(
        onTap: _scrollOn,
        radius: 16,
        color: Color.alphaBlend(EncoreColors.fillActive, EncoreColors.ink),
        border: Border.all(color: EncoreColors.border),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  context.l10n.toolsMoreBelow,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.caption,
                    weight: FontWeight.w600,
                    color: EncoreColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              AppIcon(
                TablerIcons.chevron_down,
                color: EncoreColors.textPrimary,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
