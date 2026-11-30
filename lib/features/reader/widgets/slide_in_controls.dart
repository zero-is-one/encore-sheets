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
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
          child: AnimatedOpacity(
            opacity: visible ? 1 : 0,
            duration: const Duration(milliseconds: 300),
            child: child,
          ),
        ),
      ),
    );
  }
}
