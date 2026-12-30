import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/press_tap.dart';

/// A button of the reader's top bar: an icon ([child]) with no name, which
/// [tooltip] gives on hover and long-press. It fills its row's height and is
/// bare at rest. Only while its menu is open ([active]) does it draw a line
/// along the bar's bottom edge. Acts on press.
class TopBarButton extends StatelessWidget {
  const TopBarButton({
    required this.width,
    required this.tooltip,
    required this.active,
    required this.onTap,
    required this.child,
    super.key,
  });

  static const height = 56.0;

  /// The size its icon is drawn at. [AppIcon] draws 20% larger than its
  /// size, so it takes [iconSize].
  static const iconBox = 24.0;
  static const iconSize = iconBox / 1.2;

  /// The amber line of an open menu.
  static const lineKey = ValueKey('top-bar-button-line');

  /// Room above and below the pressed surface, for its focus ring.
  static const _inset = 4.0;

  final double width;
  final String tooltip;

  /// Its menu is open.
  final bool active;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: SizedBox(
      width: width,
      // At most: a row under the title is lower.
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: _inset),
            child: PressTap(
              onPress: onTap,
              // Presses count over the bar's full height.
              minHit: height,
              child: Center(child: child),
            ),
          ),
          if (active)
            const PositionedDirectional(
              start: 10,
              end: 10,
              bottom: 0,
              height: 3,
              child: IgnorePointer(
                child: DecoratedBox(
                  key: lineKey,
                  decoration: BoxDecoration(
                    color: EncoreColors.amber,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(3),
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

/// A [TopBarButton] showing [icon], amber while [active].
class TopBarIcon extends StatefulWidget {
  const TopBarIcon({
    required this.icon,
    required this.tooltip,
    required this.width,
    required this.onTap,
    this.active = false,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final double width;
  final bool active;
  final VoidCallback onTap;

  // Score changes replace the callbacks, but usually leave everything the
  // button shows exactly as it was.
  Object get _appearance => (icon, tooltip, width, active);

  @override
  State<TopBarIcon> createState() => _TopBarIconState();
}

class _TopBarIconState extends State<TopBarIcon> {
  Widget? _button;

  /// [EncoreColors.highContrast] when [_button] was built.
  bool _contrast = EncoreColors.highContrast;

  // Read the current callback even when the button was built for a
  // previous score.
  void _tap() => widget.onTap();

  @override
  void didUpdateWidget(TopBarIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget._appearance != widget._appearance) _button = null;
  }

  @override
  Widget build(BuildContext context) {
    if (_contrast != EncoreColors.highContrast) {
      _contrast = EncoreColors.highContrast;
      _button = null;
    }
    return _button ??= TopBarButton(
      width: widget.width,
      tooltip: widget.tooltip,
      active: widget.active,
      onTap: _tap,
      child: AppIcon(
        widget.icon,
        size: TopBarButton.iconSize,
        color: widget.active ? EncoreColors.amber : EncoreColors.textPrimary,
      ),
    );
  }
}
