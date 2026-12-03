import 'package:material_ui/material_ui.dart';

/// Positions a control bar in the reader's stack and slides/fades it in from
/// [from] when [visible].
class SlideInControls extends StatelessWidget {
  const SlideInControls({
    required this.visible,
    required this.from,
    required this.child,
    this.top,
    this.bottom,
    this.horizontal = 0,
    super.key,
  });

  final bool visible;
  final Offset from;
  final Widget child;
  final double? top;
  final double? bottom;
  final double horizontal;

  /// Short, so the controls answer a tap on the page at once.
  static const _duration = Duration(milliseconds: 150);

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: top,
      bottom: bottom,
      left: horizontal,
      right: horizontal,
      child: IgnorePointer(
        ignoring: !visible,
        child: AnimatedSlide(
          offset: visible ? Offset.zero : from,
          duration: _duration,
          curve: Curves.easeOut,
          child: AnimatedOpacity(
            opacity: visible ? 1 : 0,
            duration: _duration,
            child: child,
          ),
        ),
      ),
    );
  }
}
